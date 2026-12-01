import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'migrations/v1.dart';
import 'migrations/v2.dart';
import 'migrations/v3.dart';

final class AppDatabase {
  AppDatabase({DatabaseFactory? factory, this.path})
    : _factory = factory ?? databaseFactory;

  static const schemaVersion = 3;
  static const fileName = 'market_list.db';

  final DatabaseFactory _factory;
  final String? path;
  Database? _cached;
  Future<Database>? _opening;

  Future<Database> open() {
    final cached = _cached;
    if (cached != null && cached.isOpen) return Future.value(cached);
    final inFlight = _opening;
    if (inFlight != null) return inFlight;
    final future = _openNew();
    _opening = future;
    return future;
  }

  Future<Database> _openNew() async {
    try {
      final databasePath =
          path ?? p.join(await _factory.getDatabasesPath(), fileName);

      final db = await _factory.openDatabase(
        databasePath,
        options: OpenDatabaseOptions(
          version: schemaVersion,
          singleInstance: true,
          onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
          // sqflite já executa onCreate em uma transação, incluindo a versão.
          onCreate: (db, _) async {
            await createSchemaV1(db);
            await createSchemaV2(db);
            await createSchemaV3(db);
          },
          onUpgrade: (db, oldVersion, _) async {
            if (oldVersion < 2) await createSchemaV2(db);
            if (oldVersion < 3) await createSchemaV3(db);
          },
          onDowngrade: onDatabaseVersionChangeError,
        ),
      );
      _cached = db;
      return db;
    } finally {
      _opening = null;
    }
  }
}
