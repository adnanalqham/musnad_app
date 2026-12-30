import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../core/constants/app_constants.dart';
import 'database_tables.dart';

/// Opens the bundled offline SQLite database cleanly.
/// Copies assets/database/musnad.db into app storage on first launch and
/// preserves local user tables (favorites, bookmarks, app_preferences) across
/// future bundled schema updates.
class MusnadDatabase {
  MusnadDatabase._internal(this._db);

  static MusnadDatabase? _instance;
  final Database _db;

  Database get db => _db;

  static Future<MusnadDatabase> instance() async {
    if (_instance != null) return _instance!;
    final dbPath = p.join(await getDatabasesPath(), AppConstants.databaseFileName);
    await _ensureBundledDatabase(dbPath);
    final opened = await openDatabase(
      dbPath,
      onConfigure: (database) async {
        await database.execute('PRAGMA foreign_keys = ON');
      },
    );
    await _ensureUserTables(opened);
    _instance = MusnadDatabase._internal(opened);
    return _instance!;
  }

  /// Constructor helper for unit tests running with sqflite_common_ffi.
  static Future<MusnadDatabase> openAtPath(String path) async {
    final opened = await openDatabase(
      path,
      onConfigure: (database) async {
        await database.execute('PRAGMA foreign_keys = ON');
      },
    );
    await _ensureUserTables(opened);
    return MusnadDatabase._internal(opened);
  }

  static Future<void> _ensureBundledDatabase(String targetPath) async {
    final file = File(targetPath);
    if (!await file.exists()) {
      await file.parent.create(recursive: true);
      final byteData = await rootBundle.load(AppConstants.databaseAssetPath);
      final bytes = byteData.buffer.asUint8List(
        byteData.offsetInBytes,
        byteData.lengthInBytes,
      );
      await file.writeAsBytes(bytes, flush: true);
      return;
    }

    // Check schema version; if bundled version increased, migrate user data safely
    int currentVersion = 0;
    try {
      final probe = await openReadOnlyDatabase(targetPath);
      final rows = await probe.query(
        DatabaseTables.metadata,
        where: 'key = ?',
        whereArgs: ['schema_version'],
        limit: 1,
      );
      if (rows.isNotEmpty) {
        currentVersion = int.tryParse(rows.first['value']?.toString() ?? '0') ?? 0;
      }
      await probe.close();
    } catch (_) {
      currentVersion = 0;
    }

    if (currentVersion >= AppConstants.expectedSchemaVersion) {
      return;
    }

    // Preserve local user tables before refreshing bundled content DB
    List<Map<String, Object?>> savedFavs = const [];
    List<Map<String, Object?>> savedMarks = const [];
    List<Map<String, Object?>> savedPrefs = const [];
    try {
      final oldDb = await openReadOnlyDatabase(targetPath);
      savedFavs = await oldDb.query(DatabaseTables.favorites);
      savedMarks = await oldDb.query(DatabaseTables.bookmarks);
      savedPrefs = await oldDb.query(DatabaseTables.appPreferences);
      await oldDb.close();
    } catch (_) {
      // Old DB unreadable; overwrite cleanly
    }

    final byteData = await rootBundle.load(AppConstants.databaseAssetPath);
    final bytes = byteData.buffer.asUint8List(
      byteData.offsetInBytes,
      byteData.lengthInBytes,
    );
    await file.writeAsBytes(bytes, flush: true);

    final refreshed = await openDatabase(targetPath);
    await _ensureUserTables(refreshed);
    final batch = refreshed.batch();
    for (final row in savedFavs) {
      batch.insert(
        DatabaseTables.favorites,
        {
          'entity_type': row['entity_type'],
          'entity_id': row['entity_id'],
          'created_at': row['created_at'],
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    for (final row in savedMarks) {
      batch.insert(
        DatabaseTables.bookmarks,
        {
          'entity_type': row['entity_type'],
          'entity_id': row['entity_id'],
          'tag': row['tag'] ?? '',
          'note': row['note'] ?? '',
          'created_at': row['created_at'],
          'updated_at': row['updated_at'],
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    for (final row in savedPrefs) {
      batch.insert(
        DatabaseTables.appPreferences,
        {'key': row['key'], 'value': row['value']},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
    await refreshed.close();
  }

  static Future<void> _ensureUserTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DatabaseTables.favorites} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        entity_type TEXT NOT NULL,
        entity_id INTEGER NOT NULL,
        created_at TEXT NOT NULL,
        UNIQUE(entity_type, entity_id)
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DatabaseTables.bookmarks} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        entity_type TEXT NOT NULL,
        entity_id INTEGER NOT NULL,
        tag TEXT NOT NULL DEFAULT '',
        note TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        UNIQUE(entity_type, entity_id)
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DatabaseTables.appPreferences} (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
  }

  Future<void> close() async {
    await _db.close();
    if (identical(_instance, this)) {
      _instance = null;
    }
  }
}
