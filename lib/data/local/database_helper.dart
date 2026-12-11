import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

/// Local SQLite store for the mobile app's offline sync queue.
///
/// The web system runs online only (browsers have no SQLite plugin), so on
/// web every operation is a no-op and data goes straight to the server.
class DatabaseHelper {
  static Database? _database;
  static const _dbName = 'paket_care.db';
  static const _dbVersion = 1;

  static Future<Database> get database async {
    _database ??= await _initDatabase();
    return _database!;
  }

  static Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, _dbName);
    return openDatabase(path, version: _dbVersion, onCreate: _onCreate);
  }

  static Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE users (
        id TEXT PRIMARY KEY,
        full_name TEXT NOT NULL,
        email TEXT,
        username TEXT,
        contact_number TEXT,
        role TEXT NOT NULL,
        barangay_id TEXT,
        purok_id TEXT,
        status TEXT DEFAULT 'active',
        created_at TEXT,
        updated_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE children (
        id TEXT PRIMARY KEY,
        parent_id TEXT,
        registered_by TEXT,
        full_name TEXT NOT NULL,
        date_of_birth TEXT NOT NULL,
        sex TEXT NOT NULL,
        birthplace TEXT,
        barangay_id TEXT,
        purok_id TEXT,
        birth_history TEXT,
        guardian_name TEXT,
        contact_number TEXT,
        overall_status TEXT DEFAULT 'upcoming',
        created_at TEXT,
        updated_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE vaccines (
        id TEXT PRIMARY KEY,
        vaccine_name TEXT NOT NULL,
        description TEXT,
        recommended_age TEXT NOT NULL,
        dose_number INTEGER NOT NULL DEFAULT 1,
        age_in_days INTEGER NOT NULL,
        is_active INTEGER DEFAULT 1
      )
    ''');

    await db.execute('''
      CREATE TABLE immunization_schedules (
        id TEXT PRIMARY KEY,
        child_id TEXT NOT NULL,
        vaccine_id TEXT NOT NULL,
        scheduled_date TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'upcoming',
        created_at TEXT,
        updated_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE immunization_records (
        id TEXT PRIMARY KEY,
        child_id TEXT NOT NULL,
        vaccine_id TEXT NOT NULL,
        scheduled_date TEXT,
        date_given TEXT,
        recorded_by TEXT,
        verified_by TEXT,
        status TEXT NOT NULL DEFAULT 'upcoming',
        remarks TEXT,
        sync_status TEXT DEFAULT 'pending',
        created_at TEXT,
        updated_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE notifications (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        child_id TEXT,
        title TEXT NOT NULL,
        message TEXT NOT NULL,
        notification_type TEXT NOT NULL,
        status TEXT DEFAULT 'unread',
        sent_at TEXT,
        created_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE barangays (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        municipality TEXT NOT NULL,
        created_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE puroks (
        id TEXT PRIMARY KEY,
        barangay_id TEXT NOT NULL,
        name TEXT NOT NULL,
        created_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE sync_queue (
        id TEXT PRIMARY KEY,
        table_name TEXT NOT NULL,
        record_id TEXT NOT NULL,
        action_type TEXT NOT NULL,
        payload TEXT NOT NULL,
        sync_status TEXT NOT NULL DEFAULT 'pending',
        created_at TEXT,
        synced_at TEXT
      )
    ''');
  }

  static Future<void> insert(String table, Map<String, dynamic> data) async {
    if (kIsWeb) return;
    final db = await database;
    await db.insert(table, data, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static Future<List<Map<String, dynamic>>> query(
    String table, {
    String? where,
    List<dynamic>? whereArgs,
    String? orderBy,
  }) async {
    if (kIsWeb) return const [];
    final db = await database;
    return db.query(
      table,
      where: where,
      whereArgs: whereArgs,
      orderBy: orderBy,
    );
  }

  static Future<int> update(
    String table,
    Map<String, dynamic> data, {
    required String where,
    required List<dynamic> whereArgs,
  }) async {
    if (kIsWeb) return 0;
    final db = await database;
    return db.update(table, data, where: where, whereArgs: whereArgs);
  }

  static Future<int> delete(
    String table, {
    required String where,
    required List<dynamic> whereArgs,
  }) async {
    if (kIsWeb) return 0;
    final db = await database;
    return db.delete(table, where: where, whereArgs: whereArgs);
  }
}
