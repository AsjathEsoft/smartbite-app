import 'dart:convert';

import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

/// Small persistent cache for a delivery person's read-only snapshots.
class DeliveryOfflineCache {
  Database? _database;

  Future<Database> get _db async {
    if (_database != null && _database!.isOpen) return _database!;
    final folder = await getDatabasesPath();
    _database = await openDatabase(
      path.join(folder, 'smartbite_delivery_cache.db'),
      version: 1,
      onCreate: (db, _) async {
        await db.execute(
          'CREATE TABLE snapshots (owner_id TEXT NOT NULL, cache_key TEXT NOT NULL, payload TEXT NOT NULL, updated_at TEXT NOT NULL, PRIMARY KEY(owner_id, cache_key))',
        );
      },
    );
    return _database!;
  }

  Future<void> save(String ownerId, String key, Object value) async {
    final db = await _db;
    await db.insert('snapshots', {
      'owner_id': ownerId,
      'cache_key': key,
      'payload': jsonEncode(value),
      'updated_at': DateTime.now().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<Object?> read(String ownerId, String key) async {
    final db = await _db;
    final rows = await db.query(
      'snapshots',
      columns: ['payload'],
      where: 'owner_id = ? AND cache_key = ?',
      whereArgs: [ownerId, key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return jsonDecode(rows.first['payload'] as String);
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;
  }
}
