import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ota_update/ota_update.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'theme.dart';
import 'toast.dart';

/// Reads public.app_release, offers the newest build if higher than ours.
class UpdateController extends ChangeNotifier {
  String? name;
  String? url;
  int? progress; // null = idle, 0..100 while downloading
  bool _busy = false;

  Future<void> check() async {
    if (_busy || progress != null) return;
    _busy = true;
    try {
      final rows = await Supabase.instance.client
          .from('app_release')
          .select('version_code, version_name, url')
          .order('version_code', ascending: false)
          .limit(1);
      if (rows.isEmpty) return;
      final code = (rows.first['version_code'] as num).toInt();
      final info = await PackageInfo.fromPlatform();
      final cur = int.tryParse(info.buildNumber) ?? 0;
      if (code > cur) {
        name = '${rows.first['version_name']}';
        url = '${rows.first['url']}';
      } else {
        name = null;
        url = null;
      }
      notifyListeners();
    } catch (_) {
      // offline or no table: stay silent
    } finally {
      _busy = false;
    }
  }

  void start() {
    final u = url;
    if (u == null || progress != null) return;
    progress = 0;
    notifyListeners();
    void fail() {
      progress = null;
      notifyListeners();
      toast('تعذر التحديث');
    }

    try {
      OtaUpdate().execute(u, destinationFilename: 'board-update.apk').listen(
        (e) {
          switch (e.status) {
            case OtaStatus.DOWNLOADING:
              progress = int.tryParse(e.value ?? '') ?? progress;
              notifyListeners();
            case OtaStatus.INSTALLING:
              progress = null;
              notifyListeners();
            case OtaStatus.CANCELED:
              progress = null;
              notifyListeners();
            default:
              fail();
          }
        },
        onError: (_) => fail(),
      );
    } catch (_) {
      fail();
    }
  }
}

class UpdatePill extends StatelessWidget {
  final UpdateController c;
  const UpdatePill(this.c, {super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: c,
        builder: (context, _) {
          if (c.name == null) return const SizedBox.shrink();
          final p = c.progress;
          return Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: InkWell(
              key: const Key('update-pill'),
              onTap: c.start,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                constraints: const BoxConstraints(minHeight: 44),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: C.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: C.accent),
                ),
                child: Text(
                    p == null ? 'تحديث ${c.name}' : 'تحديث ${c.name}  $p%',
                    style: bodyStyle(size: 14, w: FontWeight.w500)),
              ),
            ),
          );
        },
      );
}
