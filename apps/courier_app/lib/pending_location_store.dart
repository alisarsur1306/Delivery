import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

const _table = 'pending_locations';
const _dbName = 'courier_pending.db';

Database? _db;

Future<Database> _getDb() async {
  if (_db != null) return _db!;
  final dir = await getApplicationDocumentsDirectory();
  final path = join(dir.path, _dbName);
  _db = await openDatabase(
    path,
    version: 1,
    onCreate: (db, _) async {
      await db.execute('''
        CREATE TABLE $_table (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          courier_id TEXT NOT NULL,
          order_id TEXT NOT NULL UNIQUE,
          lat REAL NOT NULL,
          lng REAL NOT NULL,
          updated_at TEXT NOT NULL,
          created_at TEXT DEFAULT CURRENT_TIMESTAMP
        )
      ''');
    },
  );
  return _db!;
}

/// Persist pending location update for sync when offline.
Future<void> savePendingLocation({
  required String courierId,
  required String orderId,
  required double lat,
  required double lng,
  required String updatedAt,
}) async {
  if (Platform.isAndroid || Platform.isIOS) {
    try {
      final db = await _getDb();
      await db.insert(
        _table,
        {
          'courier_id': courierId,
          'order_id': orderId,
          'lat': lat,
          'lng': lng,
          'updated_at': updatedAt,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e) {
      debugPrint('savePendingLocation error: $e');
    }
  }
}

/// Read next pending update (any order), remove it, return payload for upsert.
Future<Map<String, dynamic>?> popPendingLocation() async {
  if (Platform.isAndroid || Platform.isIOS) {
    try {
      final db = await _getDb();
      final rows = await db.query(_table, orderBy: 'id ASC', limit: 1);
      if (rows.isEmpty) return null;
      final row = rows.first;
      await db.delete(_table, where: 'id = ?', whereArgs: [row['id']]);
      return {
        'courier_id': row['courier_id'],
        'order_id': row['order_id'],
        'lat': row['lat'],
        'lng': row['lng'],
        'updated_at': row['updated_at'],
      };
    } catch (e) {
      debugPrint('popPendingLocation error: $e');
      return null;
    }
  }
  return null;
}

/// Count of pending updates.
Future<int> pendingCount() async {
  if (Platform.isAndroid || Platform.isIOS) {
    try {
      final db = await _getDb();
      final result = await db.rawQuery('SELECT count(*) AS c FROM $_table');
      return result.first['c'] as int? ?? 0;
    } catch (e) {
      debugPrint('pendingCount error: $e');
      return 0;
    }
  }
  return 0;
}
