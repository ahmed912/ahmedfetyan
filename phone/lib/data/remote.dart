import 'dart:async';
import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Server error with the transient rule of SPEC section 5.
class RemoteError implements Exception {
  final bool transient;
  final bool authExpired;
  final String? code;
  final String message;
  RemoteError(this.message,
      {this.transient = false, this.authExpired = false, this.code});
  @override
  String toString() => 'RemoteError($code): $message';
}

class PullRow {
  final String col;
  final String id;
  final Map<String, dynamic> data;
  final String? updatedAt;
  PullRow(this.col, this.id, this.data, this.updatedAt);
}

class LiveEvent {
  final String type; // insert | update | delete
  final String col;
  final String id;
  final Map<String, dynamic>? data;
  final String? updatedAt;
  LiveEvent(this.type, this.col, this.id, [this.data, this.updatedAt]);
}

abstract class Remote {
  Future<void> upsert(String col, String id, Map<String, dynamic> data);
  Future<void> apply(String col, String id, List ops);
  Future<void> update(String col, String id, Map<String, dynamic> patch);
  Future<Map<String, dynamic>?> getOne(String col, String id);
  Future<void> delete(String col, String id);
  Future<List<PullRow>> pull(List<String> cols, String? since, int from);
  Future<List<PullRow>> pullSettings();
  Stream<LiveEvent> live();
  Future<void> refreshSession();
}

bool _transientCode(String? c) {
  if (c == null || c.isEmpty) return false;
  if (c.startsWith('08') || c.startsWith('57') || c.startsWith('53')) {
    return true;
  }
  if (c.startsWith('PGRST3')) return true;
  final n = int.tryParse(c);
  if (n != null) return n == 0 || n == 408 || n == 429 || n >= 500;
  return false;
}

RemoteError mapError(Object e) {
  if (e is RemoteError) return e;
  if (e is PostgrestException) {
    final msg = e.message;
    final jwt = RegExp("jwt expired", caseSensitive: false).hasMatch(msg) ||
        e.code == 'PGRST301' ||
        e.code == '401';
    return RemoteError(msg,
        code: e.code, transient: jwt || _transientCode(e.code), authExpired: jwt);
  }
  if (e is AuthException) {
    final jwt = RegExp("jwt expired", caseSensitive: false).hasMatch(e.message) || e.statusCode == '401';
    return RemoteError(e.message,
        code: e.statusCode, transient: false, authExpired: jwt);
  }
  if (e is SocketException || e is TimeoutException || e is HandshakeException) {
    return RemoteError(e.toString(), transient: true, code: 'network');
  }
  final t = e.runtimeType.toString();
  if (t == 'ClientException' || t == 'WebSocketException') {
    return RemoteError(e.toString(), transient: true, code: 'network');
  }
  return RemoteError(e.toString(), code: 'failed');
}

class SupabaseRemote implements Remote {
  final SupabaseClient c;
  SupabaseRemote(this.c);

  String get _uid {
    final u = c.auth.currentUser?.id;
    if (u == null) {
      throw RemoteError('Not signed in',
          transient: false, authExpired: true, code: '401');
    }
    return u;
  }

  Future<T> _w<T>(Future<T> Function() f) async {
    try {
      return await f();
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<void> upsert(String col, String id, Map<String, dynamic> data) =>
      _w(() async {
        await c.from('docs').upsert({
          'owner': _uid,
          'col': col,
          'id': id,
          'data': data,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        });
      });

  @override
  Future<void> apply(String col, String id, List ops) => _w(() async {
        await c.rpc('doc_apply',
            params: {'p_col': col, 'p_id': id, 'p_ops': ops});
      });

  @override
  Future<void> update(String col, String id, Map<String, dynamic> patch) =>
      _w(() async {
        await c.rpc('doc_update',
            params: {'p_col': col, 'p_id': id, 'p_patch': patch});
      });

  @override
  Future<Map<String, dynamic>?> getOne(String col, String id) => _w(() async {
        final r = await c
            .from('docs')
            .select('data')
            .eq('col', col)
            .eq('id', id)
            .maybeSingle();
        if (r == null) return null;
        return (r['data'] as Map).cast<String, dynamic>();
      });

  @override
  Future<void> delete(String col, String id) => _w(() async {
        await c
            .from('docs')
            .delete()
            .eq('owner', _uid)
            .eq('col', col)
            .eq('id', id);
      });

  List<PullRow> _rows(List r) => r
      .map((x) => PullRow(x['col'] as String, x['id'] as String,
          (x['data'] as Map).cast<String, dynamic>(), x['updated_at'] as String?))
      .toList();

  @override
  Future<List<PullRow>> pull(List<String> cols, String? since, int from) =>
      _w(() async {
        var q = c.from('docs').select('col,id,data,updated_at').inFilter('col', cols);
        if (since != null) q = q.gt('updated_at', since);
        final r = await q.order('updated_at').range(from, from + 999);
        return _rows(r);
      });

  @override
  Future<List<PullRow>> pullSettings() => _w(() async {
        final r = await c
            .from('docs')
            .select('col,id,data,updated_at')
            .eq('col', 'settings')
            .inFilter('id', ['finance', 'prefs']);
        return _rows(r);
      });

  @override
  Stream<LiveEvent> live() {
    late StreamController<LiveEvent> ctl;
    RealtimeChannel? ch;
    ctl = StreamController<LiveEvent>(
      onListen: () {
        ch = c.channel('docs-phone').onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'docs',
          callback: (p) {
            final isDel = p.eventType == PostgresChangeEvent.delete;
            final m = isDel ? p.oldRecord : p.newRecord;
            final col = m['col'] as String?, id = m['id'] as String?;
            if (col == null || id == null) return;
            final d = m['data'];
            ctl.add(LiveEvent(
              isDel
                  ? 'delete'
                  : (p.eventType == PostgresChangeEvent.insert ? 'insert' : 'update'),
              col,
              id,
              d is Map ? d.cast<String, dynamic>() : null,
              m['updated_at'] as String?,
            ));
          },
        ).subscribe();
      },
      onCancel: () async {
        if (ch != null) await c.removeChannel(ch!);
      },
    );
    return ctl.stream;
  }

  @override
  Future<void> refreshSession() => _w(() async {
        await c.auth.refreshSession();
      });
}

/// Meal photo storage (Supabase Storage bucket `meals`, private).
abstract class MealPhotos {
  String? get uid;
  Future<void> upload(String path, String localFile);
  Future<String> signedUrl(String path);
}

class SupabaseMealPhotos implements MealPhotos {
  final SupabaseClient c;
  SupabaseMealPhotos(this.c);
  @override
  String? get uid => c.auth.currentUser?.id;
  @override
  Future<void> upload(String path, String localFile) async {
    await c.storage.from('meals').upload(path, File(localFile),
        fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: true));
  }

  @override
  Future<String> signedUrl(String path) =>
      c.storage.from('meals').createSignedUrl(path, 3600);
}
