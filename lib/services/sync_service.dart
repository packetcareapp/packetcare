import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../config/app_config.dart';
import '../../config/constants.dart';
import '../../data/local/database_helper.dart';
import '../../models/models.dart';

class SyncPayloadMapper {
  static Map<String, dynamic> mapRow({
    required String tableName,
    required String actionType,
    required Map<String, dynamic> payload,
  }) {
    if (actionType != 'insert' && actionType != 'update') {
      throw ArgumentError('Unsupported sync action: $actionType');
    }

    final row = Map<String, dynamic>.from(payload);
    switch (tableName) {
      case 'children':
        row.remove('barangay_name');
        row.remove('purok_name');
        row.remove('overall_status');
        return row;
      case 'immunization_records':
        row.remove('vaccine_name');
        row.remove('sync_status');
        row['sync_status'] = 'synced';
        return row;
      case 'immunization_schedules':
        row.remove('vaccine_name');
        row.remove('recommended_age');
        return row;
      default:
        throw ArgumentError('Unsupported sync table: $tableName');
    }
  }
}

class SyncService {
  final _uuid = const Uuid();

  Future<bool> get isOnline async {
    final result = await Connectivity().checkConnectivity();
    return !result.contains(ConnectivityResult.none);
  }

  Future<void> queueForSync({
    required String tableName,
    required String recordId,
    required String actionType,
    required Map<String, dynamic> payload,
  }) async {
    await DatabaseHelper.insert('sync_queue', {
      'id': _uuid.v4(),
      'table_name': tableName,
      'record_id': recordId,
      'action_type': actionType,
      'payload': jsonEncode(payload),
      'sync_status': 'pending',
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<Map<String, dynamic>>> getPendingItems() async {
    return DatabaseHelper.query(
      'sync_queue',
      where: 'sync_status = ?',
      whereArgs: ['pending'],
      orderBy: 'created_at ASC',
    );
  }

  Future<List<Map<String, dynamic>>> getFailedItems() async {
    return DatabaseHelper.query(
      'sync_queue',
      where: 'sync_status = ?',
      whereArgs: ['failed'],
      orderBy: 'created_at ASC',
    );
  }

  Future<int> get pendingCount async {
    final items = await getPendingItems();
    return items.length;
  }

  Future<SyncStatus> getSyncStatus() async {
    final online = await isOnline;
    if (!online) return SyncStatus.offline;
    final pending = await pendingCount;
    if (pending > 0) return SyncStatus.pending;
    return SyncStatus.synced;
  }

  Future<DateTime?> getLastSyncTime() async {
    final items = await DatabaseHelper.query(
      'sync_queue',
      where: 'sync_status = ?',
      whereArgs: ['synced'],
      orderBy: 'synced_at DESC',
    );
    if (items.isEmpty) return null;
    return DateTime.tryParse(items.first['synced_at'] as String? ?? '');
  }

  Future<bool> syncNow() async {
    if (!await isOnline) return false;
    if (AppConfig.useMockData) {
      final pending = await getPendingItems();
      for (final item in pending) {
        await DatabaseHelper.update(
          'sync_queue',
          {
            'sync_status': 'synced',
            'synced_at': DateTime.now().toIso8601String(),
          },
          where: 'id = ?',
          whereArgs: [item['id']],
        );
      }
      return true;
    }
    if (!AppConfig.isSupabaseConfigured) {
      return false;
    }

    final client = Supabase.instance.client;
    final pending = await getPendingItems();
    var syncedAll = true;
    for (final item in pending) {
      try {
        final tableName = item['table_name'] as String;
        final actionType = item['action_type'] as String;
        final payload = jsonDecode(item['payload'] as String);
        if (payload is! Map) throw ArgumentError('Invalid queued payload');

        final row = SyncPayloadMapper.mapRow(
          tableName: tableName,
          actionType: actionType,
          payload: Map<String, dynamic>.from(payload),
        );

        await client.from(tableName).upsert(row, onConflict: 'id');
        await DatabaseHelper.update(
          'sync_queue',
          {
            'sync_status': 'synced',
            'synced_at': DateTime.now().toIso8601String(),
          },
          where: 'id = ?',
          whereArgs: [item['id']],
        );
      } on PostgrestException catch (_) {
        syncedAll = false;
        await _markFailed(item);
      } on ArgumentError catch (_) {
        syncedAll = false;
        await _markFailed(item);
      } on FormatException catch (_) {
        syncedAll = false;
        await _markFailed(item);
      }
    }
    return syncedAll;
  }

  Future<void> _markFailed(Map<String, dynamic> item) async {
    await DatabaseHelper.update(
      'sync_queue',
      {'sync_status': 'failed'},
      where: 'id = ?',
      whereArgs: [item['id']],
    );
  }

  Future<void> saveChildOffline(Child child) async {
    await DatabaseHelper.insert('children', child.toJson());
    await queueForSync(
      tableName: 'children',
      recordId: child.id,
      actionType: 'insert',
      payload: child.toJson(),
    );
  }

  Future<void> saveRecordOffline(ImmunizationRecord record) async {
    await DatabaseHelper.insert('immunization_records', record.toJson());
    await queueForSync(
      tableName: 'immunization_records',
      recordId: record.id,
      actionType: 'insert',
      payload: record.toJson(),
    );
  }
}
