import 'package:flutter_test/flutter_test.dart';
import 'package:paket_care/services/sync_service.dart';

void main() {
  group('cloud sync payload mapping', () {
    test('maps queued child payload to database columns', () {
      final row = SyncPayloadMapper.mapRow(
        tableName: 'children',
        actionType: 'insert',
        payload: {
          'id': 'child-1',
          'full_name': 'Baby Test',
          'date_of_birth': '2026-01-01',
          'sex': 'Female',
          'address': 'Purok 1',
          'barangay_name': 'Derived display field',
          'overall_status': 'upcoming',
        },
      );

      expect(row['id'], 'child-1');
      expect(row['address'], 'Purok 1');
      expect(row.containsKey('barangay_name'), isFalse);
      expect(row.containsKey('overall_status'), isFalse);
    });

    test('rejects unsupported sync tables', () {
      expect(
        () => SyncPayloadMapper.mapRow(
          tableName: 'secret_table',
          actionType: 'insert',
          payload: const {},
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('maps clinical record payload and removes local-only fields', () {
      final row = SyncPayloadMapper.mapRow(
        tableName: 'immunization_records',
        actionType: 'update',
        payload: {
          'id': 'record-1',
          'child_id': 'child-1',
          'vaccine_id': 'vaccine-1',
          'vaccine_name': 'BCG',
          'sync_status': 'pending',
          'date_given': '2026-11-28',
          'status': 'completed',
        },
      );

      expect(row['id'], 'record-1');
      expect(row['sync_status'], 'synced');
      expect(row.containsKey('vaccine_name'), isFalse);
    });
  });
}
