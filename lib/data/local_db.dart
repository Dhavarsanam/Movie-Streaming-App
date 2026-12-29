import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

/// Everything one user's profile remembers between launches.
class SavedData {
  SavedData(this.settings, this.watchlist, this.history, this.downloads, this.reminders);

  final Map<String, String> settings;
  final Set<String> watchlist;

  /// Oldest first.
  final Map<String, double> history;
  final Map<String, double> downloads;
  final Map<String, DateTime> reminders;
}

/// One user's SQLite file. Every user has their own, so lists never mix.
class LocalDb {
  LocalDb._(this._db);

  final Database _db;
  Future<void> _writes = Future.value();

  /// Queues a write, so that [close] can wait for everything still unsaved.
  Future<void> _write(Future<void> Function() action) =>
      _writes = _writes.then((_) => action()).catchError((Object error) {
        debugPrint('Could not save: $error');
      });

  static Future<LocalDb> open(String name, {DatabaseFactory? factory, String? folder}) async {
    final f = factory ?? databaseFactory;
    final db = await f.openDatabase(
      '${folder ?? await f.getDatabasesPath()}/lumora_$name.db',
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) async {
          await db.execute('CREATE TABLE settings(key TEXT PRIMARY KEY, value TEXT NOT NULL)');
          await db.execute('CREATE TABLE watchlist(movie_id TEXT PRIMARY KEY)');
          for (final table in ['history', 'downloads']) {
            await db.execute(
                'CREATE TABLE $table(movie_id TEXT PRIMARY KEY, progress REAL NOT NULL)');
          }
          await db.execute(
              'CREATE TABLE reminders(movie_id TEXT PRIMARY KEY, at INTEGER NOT NULL)');
        },
      ),
    );
    return LocalDb._(db);
  }

  Future<SavedData> load() async {
    // Replacing a row gives it a new rowid, so this order is "last touched".
    Future<Map<String, double>> progress(String table) async => {
          for (final r in await _db.query(table, orderBy: 'rowid'))
            r['movie_id'] as String: (r['progress'] as num).toDouble(),
        };
    return SavedData(
      {
        for (final r in await _db.query('settings')) r['key'] as String: r['value'] as String,
      },
      {
        for (final r in await _db.query('watchlist', orderBy: 'rowid')) r['movie_id'] as String,
      },
      await progress('history'),
      await progress('downloads'),
      {
        for (final r in await _db.query('reminders'))
          r['movie_id'] as String: DateTime.fromMillisecondsSinceEpoch(r['at'] as int),
      },
    );
  }

  Future<void> saveSettings(Map<String, String> values) => _write(() async {
        final batch = _db.batch();
        values.forEach((key, value) => batch.insert(
              'settings',
              {'key': key, 'value': value},
              conflictAlgorithm: ConflictAlgorithm.replace,
            ));
        await batch.commit(noResult: true);
      });

  Future<void> save(String table, Map<String, Object> row) => _write(
      () => _db.insert(table, row, conflictAlgorithm: ConflictAlgorithm.replace));

  Future<void> remove(String table, String id) =>
      _write(() => _db.delete(table, where: 'movie_id = ?', whereArgs: [id]));

  Future<void> close() async {
    await _writes;
    await _db.close();
  }
}
