import 'dart:convert';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class Doc {
  final String col;
  final String id;
  final Map<String, dynamic> data;
  final String? updatedAt;
  Doc(this.col, this.id, this.data, [this.updatedAt]);
}

class OutboxRow {
  final int seq;
  final String uid;
  final String op; // set | apply | del
  final String col;
  final String id;
  final String? body;
  final String status; // pending | held
  final int tries;
  final int nextAt;
  final String? lastError;
  final int createdAt;
  OutboxRow({
    required this.seq,
    required this.uid,
    required this.op,
    required this.col,
    required this.id,
    this.body,
    this.status = 'pending',
    this.tries = 0,
    this.nextAt = 0,
    this.lastError,
    required this.createdAt,
  });

  factory OutboxRow.fromMap(Map<String, Object?> m) => OutboxRow(
        seq: m['seq'] as int,
        uid: m['uid'] as String,
        op: m['op'] as String,
        col: m['col'] as String,
        id: m['id'] as String,
        body: m['body'] as String?,
        status: m['status'] as String,
        tries: m['tries'] as int,
        nextAt: m['next_at'] as int,
        lastError: m['last_error'] as String?,
        createdAt: m['created_at'] as int,
      );

  dynamic get bodyJson => body == null ? null : jsonDecode(body!);
}

const dbVersion = 1;

Future<void> _create(Database db, int v) async {
  await db.execute(
      'CREATE TABLE docs(col TEXT NOT NULL, id TEXT NOT NULL, data TEXT NOT NULL, updated_at TEXT, PRIMARY KEY(col,id))');
  await db.execute(
      "CREATE TABLE outbox(seq INTEGER PRIMARY KEY AUTOINCREMENT, uid TEXT NOT NULL, op TEXT NOT NULL, col TEXT NOT NULL, id TEXT NOT NULL, body TEXT, status TEXT NOT NULL DEFAULT 'pending', tries INTEGER NOT NULL DEFAULT 0, next_at INTEGER NOT NULL DEFAULT 0, last_error TEXT, created_at INTEGER NOT NULL)");
  await db.execute('CREATE TABLE meta(k TEXT PRIMARY KEY, v TEXT)');
}

/// Opens phone.db. Pass [path] = inMemoryDatabasePath in tests.
Future<Database> openPhoneDb({String? path, DatabaseFactory? factory}) async {
  final f = factory ?? databaseFactory;
  final full = path ?? p.join(await f.getDatabasesPath(), 'phone.db');
  return f.openDatabase(
    full,
    options: OpenDatabaseOptions(
        version: dbVersion, onCreate: _create, singleInstance: false),
  );
}
