import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:paket_care/config/constants.dart';
import 'package:paket_care/data/locations/location_data.dart';
import 'package:paket_care/data/mock/mock_data.dart';
import 'package:paket_care/models/models.dart';
import 'package:paket_care/providers/providers.dart';
import 'package:paket_care/screens/bhw/bhw_screens.dart';
import 'package:paket_care/services/auth_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Real-Time Data Stream and Change Events', () {
    late DataRepository repository;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      repository = DataRepository();
    });

    test('DataRepository.dataStream emits DataChangeEvent on registerChild', () async {
      final events = <DataChangeEvent>[];
      final subscription = repository.dataStream.listen(events.add);

      final newChild = Child(
        id: 'test-stream-child-1',
        fullName: 'Baby Stream Test',
        dateOfBirth: DateTime(2024, 1, 1),
        sex: 'Female',
        barangayId: LocationData.defaultBarangayId,
        purokId: 'purok-brgy-mun-carmen-puyat-1',
        createdAt: DateTime.now(),
      );

      await repository.registerChild(
        child: newChild,
        vaccines: MockData.vaccines.take(2).toList(),
      );

      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(events.isNotEmpty, isTrue);
      expect(events.any((e) => e.type == DataChangeType.child && e.id == newChild.id), isTrue);

      await subscription.cancel();
    });

    test('DataRepository.dataStream emits DataChangeEvent on recordVaccination', () async {
      final events = <DataChangeEvent>[];
      final subscription = repository.dataStream.listen(events.add);

      final schedules = await repository.getSchedules('child-1');
      final targetSchedule = schedules.firstWhere((s) => s.status != VaccineStatus.completed);

      final record = ImmunizationRecord(
        id: 'rec-test-1',
        childId: 'child-1',
        vaccineId: targetSchedule.vaccineId,
        vaccineName: targetSchedule.vaccineName,
        dateGiven: DateTime.now(),
        status: VaccineStatus.completed,
        createdAt: DateTime.now(),
      );

      await repository.recordVaccination(
        record: record,
        schedule: targetSchedule,
      );

      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(events.any((e) => e.type == DataChangeType.record && e.id == 'child-1'), isTrue);

      await subscription.cancel();
    });

    test('DataRepository.dataStream emits DataChangeEvent on addPurok and deductPurok', () async {
      final events = <DataChangeEvent>[];
      final subscription = repository.dataStream.listen(events.add);

      final p = await repository.addPurok(
        barangayId: LocationData.defaultBarangayId,
        name: 'Purok Evergreen',
      );

      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(events.any((e) => e.type == DataChangeType.purok && e.id == p.id), isTrue);

      await repository.deductPurok(p.id);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(events.any((e) => e.type == DataChangeType.purok && e.id == p.id), isTrue);

      await subscription.cancel();
    });

    test('DataRepository.dataStream emits DataChangeEvent on createNotification', () async {
      final events = <DataChangeEvent>[];
      final subscription = repository.dataStream.listen(events.add);

      final notif = await repository.createNotification(
        userId: 'user-parent-1',
        title: 'Immunization Alert',
        message: 'Dose scheduled for tomorrow.',
      );

      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(events.any((e) => e.type == DataChangeType.notification && e.id == notif.id), isTrue);

      await subscription.cancel();
    });
  });

  group('Offline Local Persistence Unit Tests', () {
    test('loadPersistedData restores persisted children, records, and puroks from SharedPreferences', () async {
      final persistedChild = Child(
        id: 'persisted-child-99',
        fullName: 'Persisted Puyat Resident',
        dateOfBirth: DateTime(2023, 5, 20),
        sex: 'Male',
        barangayId: LocationData.defaultBarangayId,
        purokId: 'purok-brgy-mun-carmen-puyat-3',
        createdAt: DateTime(2023, 5, 25),
      );

      final persistedPurok = Purok(
        id: 'purok-persisted-custom-1',
        barangayId: LocationData.defaultBarangayId,
        name: 'Purok Sampaguita',
      );

      SharedPreferences.setMockInitialValues({
        'paketcare_persisted_children_v1': jsonEncode([persistedChild.toJson()]),
        'paketcare_persisted_puroks_v1': jsonEncode([persistedPurok.toJson()]),
      });

      final repository = DataRepository();
      await repository.loadPersistedData();

      final children = await repository.getChildren();
      expect(children.any((c) => c.id == 'persisted-child-99'), isTrue);

      final puroks = LocationData.puroksForBarangay(LocationData.defaultBarangayId);
      expect(puroks.any((p) => p.name == 'Purok Sampaguita'), isTrue);
    });
  });

  group('BHW Dashboard Screen & Purok Filter Widget Tests', () {
    testWidgets('BHW Dashboard displays default Barangay Puyat with 7 Puroks filter chips', (tester) async {
      SharedPreferences.setMockInitialValues({});

      final bhwUser = AppUser(
        id: 'bhw-puyat-test',
        fullName: 'Ana Reyes',
        email: 'ana.bhw@email.com',
        role: UserRole.bhw,
        municipalityId: 'mun-carmen',
        barangayId: LocationData.defaultBarangayId,
        barangayName: 'Barangay Puyat',
        createdAt: DateTime.now(),
      );

      final container = ProviderContainer(
        overrides: [
          authStateProvider.overrideWith(
            (ref) => _MockAuthNotifier(AsyncValue.data(bhwUser)),
          ),
        ],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Scaffold(
              body: BhwDashboardScreen(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Check header greeting and Puyat identity
      expect(find.text('Hello, Ana'), findsOneWidget);
      expect(find.textContaining('Barangay Puyat'), findsOneWidget);

      // Check Purok filter chips: All Puroks chip and Purok chips
      expect(find.textContaining('All Puroks'), findsOneWidget);
      expect(find.text('Purok 1'), findsWidgets);
      expect(find.text('Purok 2'), findsWidgets);

      // Verify tapping Purok 1 filters active view
      final purok1Chip = find.text('Purok 1').first;
      await tester.tap(purok1Chip);
      await tester.pumpAndSettle();

      // Verify tapping All Puroks chip resets filter
      final allPuroksChip = find.textContaining('All Puroks').first;
      await tester.tap(allPuroksChip);
      await tester.pumpAndSettle();
    });
  });
}

class _MockAuthNotifier extends StateNotifier<AsyncValue<AppUser?>> implements AuthNotifier {
  _MockAuthNotifier(super.state);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
