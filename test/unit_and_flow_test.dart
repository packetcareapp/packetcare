import 'package:flutter_test/flutter_test.dart';
import 'package:paket_care/config/constants.dart';
import 'package:paket_care/data/locations/location_data.dart';
import 'package:paket_care/data/mock/mock_data.dart';
import 'package:paket_care/models/models.dart';
import 'package:paket_care/services/auth_service.dart';
import 'package:paket_care/services/csv_exporter.dart';
import 'package:paket_care/services/immunization_schedule_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

AppUser get _bhw => MockData.users.firstWhere((u) => u.role == UserRole.bhw);
AppUser get _nurse =>
    MockData.users.firstWhere((u) => u.role == UserRole.nurse);

void main() {
  group('AppUser Model Tests', () {
    test('copyWith preserves and updates municipality fields', () {
      final user = AppUser(
        id: 'u1',
        fullName: 'Juan Dela Cruz',
        role: UserRole.parent,
        municipalityId: 'mun-carcar',
        municipalityName: 'Carcar City',
        barangayId: 'b1',
        barangayName: 'Barangay 1',
        createdAt: DateTime.now(),
      );

      final updated = user.copyWith(fullName: 'Juan Updated');
      expect(updated.fullName, equals('Juan Updated'));
      expect(updated.municipalityId, equals('mun-carcar'));
      expect(updated.municipalityName, equals('Carcar City'));
      expect(updated.barangayName, equals('Barangay 1'));

      final changedMunicipality = user.copyWith(
        municipalityId: 'mun-san-fernando',
        municipalityName: 'San Fernando',
      );
      expect(changedMunicipality.municipalityId, equals('mun-san-fernando'));
      expect(changedMunicipality.municipalityName, equals('San Fernando'));
    });
  });

  group('Child Model Tests', () {
    test('ageInMonths correctly accounts for day of month', () {
      final now = DateTime.now();
      // Born 15 days ago (same month or last month, but less than 1 full month)
      final infant10Days = Child(
        id: 'c1',
        fullName: 'Baby One',
        dateOfBirth: now.subtract(const Duration(days: 10)),
        sex: 'Male',
        createdAt: now,
      );
      expect(infant10Days.ageInMonths, equals(0));
      expect(infant10Days.ageLabel, contains('days'));

      // Newborn born today
      final newborn = Child(
        id: 'c2',
        fullName: 'Newborn Baby',
        dateOfBirth: now,
        sex: 'Female',
        createdAt: now,
      );
      expect(newborn.ageInMonths, equals(0));
      expect(newborn.ageLabel, equals('Newborn'));
    });

    test('copyWith updates child details', () {
      final now = DateTime.now();
      final child = Child(
        id: 'c1',
        fullName: 'Original Name',
        dateOfBirth: now.subtract(const Duration(days: 90)),
        sex: 'Male',
        createdAt: now,
      );

      final updated = child.copyWith(
        fullName: 'Updated Name',
        overallStatus: VaccineStatus.completed,
      );
      expect(updated.fullName, equals('Updated Name'));
      expect(updated.overallStatus, equals(VaccineStatus.completed));
      expect(updated.dateOfBirth, equals(child.dateOfBirth));
    });
  });

  group('ImmunizationScheduleService Tests', () {
    test('computeChildOverallStatus handles empty schedules correctly', () {
      final status = ImmunizationScheduleService.computeChildOverallStatus([]);
      expect(status, equals(VaccineStatus.upcoming));
    });

    test('computeChildOverallStatus prioritizes overdue and due', () {
      final now = DateTime.now();
      final overdueSchedule = ImmunizationSchedule(
        id: 's1',
        childId: 'c1',
        vaccineId: 'v1',
        scheduledDate: now.subtract(const Duration(days: 30)),
        status: VaccineStatus.overdue,
      );
      final dueSchedule = ImmunizationSchedule(
        id: 's2',
        childId: 'c1',
        vaccineId: 'v2',
        scheduledDate: now,
        status: VaccineStatus.due,
      );
      final completedSchedule = ImmunizationSchedule(
        id: 's3',
        childId: 'c1',
        vaccineId: 'v3',
        scheduledDate: now.subtract(const Duration(days: 60)),
        status: VaccineStatus.completed,
      );

      expect(
        ImmunizationScheduleService.computeChildOverallStatus([
          overdueSchedule,
          dueSchedule,
        ]),
        equals(VaccineStatus.overdue),
      );
      expect(
        ImmunizationScheduleService.computeChildOverallStatus([
          dueSchedule,
          completedSchedule,
        ]),
        equals(VaccineStatus.due),
      );
      expect(
        ImmunizationScheduleService.computeChildOverallStatus([
          completedSchedule,
        ]),
        equals(VaccineStatus.completed),
      );
    });

    test(
      'recalculateSchedulesWithIntervals enforces 28-day minimum interval between doses',
      () {
        final now = DateTime(2026, 10, 1);
        final penta1Given = DateTime(2026, 9, 20); // Dose 1 given on Sept 20
        final penta1 = ImmunizationSchedule(
          id: 's1',
          childId: 'c1',
          vaccineId: 'v3',
          vaccineName: 'Pentavalent (Dose 1)',
          scheduledDate: DateTime(2026, 8, 1),
          dateGiven: penta1Given,
          status: VaccineStatus.completed,
        );
        final penta2 = ImmunizationSchedule(
          id: 's2',
          childId: 'c1',
          vaccineId: 'v4',
          vaccineName: 'Pentavalent (Dose 2)',
          scheduledDate: DateTime(2026, 9, 1), // Original date is in the past
          status: VaccineStatus.overdue,
        );

        final recalculated =
            ImmunizationScheduleService.recalculateSchedulesWithIntervals([
              penta1,
              penta2,
            ], now: now);

        // Penta 2 scheduled date must be at least penta1Given + 28 days (Oct 18, 2026)
        expect(
          recalculated[1].scheduledDate,
          equals(penta1Given.add(const Duration(days: 28))),
        );
        // Oct 18 is in the future relative to Oct 1, so it should be upcoming, not overdue
        expect(recalculated[1].status, equals(VaccineStatus.upcoming));
      },
    );
  });

  group('DataRepository Mock Mode Tests', () {
    final repo = DataRepository();

    test('registerChild persists child and schedules in mock data', () async {
      final newChild = Child(
        id: 'test-child-${DateTime.now().millisecondsSinceEpoch}',
        fullName: 'Test Child Mock',
        dateOfBirth: DateTime(2024, 1, 1),
        sex: 'Female',
        barangayId: 'b1',
        barangayName: 'Barangay 1',
        createdAt: DateTime.now(),
      );

      final registered = await repo.registerChild(
        child: newChild,
        vaccines: MockData.vaccines,
        actor: _bhw,
      );

      expect(registered.id, equals(newChild.id));
      final storedChild = await repo.getChild(newChild.id);
      expect(storedChild, isNotNull);
      expect(storedChild!.fullName, equals('Test Child Mock'));

      final schedules = await repo.getSchedules(newChild.id);
      expect(schedules, isNotEmpty);
      expect(schedules.length, equals(MockData.vaccines.length));
    });

    test(
      'recordVaccination updates schedule to completed and updates overall child status',
      () async {
        final childId =
            'test-child-vaccine-${DateTime.now().millisecondsSinceEpoch}';
        final newChild = Child(
          id: childId,
          fullName: 'Vaccine Test Child',
          dateOfBirth: DateTime.now().subtract(const Duration(days: 300)),
          sex: 'Male',
          createdAt: DateTime.now(),
        );

        await repo.registerChild(
          child: newChild,
          vaccines: MockData.vaccines,
          actor: _bhw,
        );
        final schedules = await repo.getSchedules(childId);
        final firstSchedule = schedules.first;

        final now = DateTime.now();
        final record = ImmunizationRecord(
          id: 'rec-1',
          childId: childId,
          vaccineId: firstSchedule.vaccineId,
          vaccineName: firstSchedule.vaccineName,
          scheduledDate: firstSchedule.scheduledDate,
          dateGiven: now,
          status: VaccineStatus.completed,
          createdAt: now,
        );

        await repo.recordVaccination(
          record: record,
          schedule: firstSchedule,
          actor: _nurse,
        );

        final updatedSchedules = await repo.getSchedules(childId);
        final updatedTarget = updatedSchedules.firstWhere(
          (s) => s.id == firstSchedule.id,
        );
        expect(updatedTarget.status, equals(VaccineStatus.completed));
        expect(updatedTarget.dateGiven, equals(now));
        expect(MockData.records.any((r) => r.id == 'rec-1'), isTrue);
      },
    );

    test(
      'markNotificationRead marks notification as read in mock data',
      () async {
        final notif = AppNotification(
          id: 'test-notif-1',
          userId: 'user-parent-1',
          title: 'Test',
          message: 'Message',
          type: NotificationType.due,
          isRead: false,
          createdAt: DateTime.now(),
        );
        MockData.notifications.add(notif);

        await repo.markNotificationRead('test-notif-1');
        final userNotifs = await repo.getNotifications('user-parent-1');
        final updatedNotif = userNotifs.firstWhere(
          (n) => n.id == 'test-notif-1',
        );
        expect(updatedNotif.isRead, isTrue);
      },
    );

    test(
      'markAllNotificationsRead updates only the requested user in mock data',
      () async {
        final ownUnread = AppNotification(
          id: 'own-unread',
          userId: 'user-parent-1',
          title: 'Own unread',
          message: 'Message',
          type: NotificationType.reminder,
          isRead: false,
          createdAt: DateTime.now(),
        );
        final otherUnread = AppNotification(
          id: 'other-unread',
          userId: 'user-parent-2',
          title: 'Other unread',
          message: 'Message',
          type: NotificationType.due,
          isRead: false,
          createdAt: DateTime.now(),
        );
        MockData.notifications.addAll([ownUnread, otherUnread]);

        await repo.markAllNotificationsRead('user-parent-1');

        final ownNotifs = await repo.getNotifications('user-parent-1');
        final otherNotifs = await repo.getNotifications('user-parent-2');
        expect(ownNotifs.every((n) => n.isRead), isTrue);
        expect(otherNotifs.every((n) => n.isRead), isFalse);
      },
    );

    test('getDefaulters returns defaulter list in mock data', () async {
      final defaulters = await repo.getDefaulters();
      expect(defaulters, isA<List<DefaulterEntry>>());
    });

    test(
      'getMunicipalCoverage returns coverage list with only Carmen',
      () async {
        final list = await repo.getMunicipalCoverage();
        expect(list, isNotEmpty);
        expect(list.length, equals(1));
        expect(list.first.municipality.name, equals('Carmen'));
        expect(list.first.barangays.length, equals(1));
        expect(
          list.first.barangays.single.id,
          equals(LocationData.defaultBarangayId),
        );
      },
    );

    test(
      'BHW updates child records; child profiles are never deleted',
      () async {
        final childId = 'crud-child-${DateTime.now().millisecondsSinceEpoch}';
        final child = Child(
          id: childId,
          fullName: 'CRUD Initial Name',
          dateOfBirth: DateTime(2023, 1, 1),
          sex: 'Male',
          createdAt: DateTime.now(),
        );
        await repo.registerChild(
          child: child,
          vaccines: MockData.vaccines,
          actor: _bhw,
        );

        final updated = child.copyWith(
          fullName: 'CRUD Updated Name',
          guardianName: 'Updated Guardian',
        );
        await repo.updateChild(updated, actor: _bhw);

        final fetched = await repo.getChild(childId);
        expect(fetched?.fullName, equals('CRUD Updated Name'));
        expect(fetched?.guardianName, equals('Updated Guardian'));

        // The profile and its immunization record remain in place.
        expect(await repo.getSchedules(childId), isNotEmpty);
      },
    );

    test(
      'updateUser and deleteUser perform full CRUD on user accounts',
      () async {
        final testUser = AppUser(
          id: 'test-crud-user-1',
          fullName: 'Initial BHW',
          role: UserRole.bhw,
          status: AccountStatus.active,
          contactNumber: '09123456789',
          createdAt: DateTime.now(),
        );
        MockData.users.add(testUser);

        final updated = testUser.copyWith(
          fullName: 'Updated BHW Name',
          contactNumber: '09998887766',
        );
        await repo.updateUser(updated);

        final stored = MockData.users.firstWhere((u) => u.id == testUser.id);
        expect(stored.fullName, equals('Updated BHW Name'));
        expect(stored.contactNumber, equals('09998887766'));

        await repo.deleteUser(testUser.id);
        expect(MockData.users.any((u) => u.id == testUser.id), isFalse);
      },
    );

    test(
      'revertVaccination, updateVaccinationRecord, and follow-up work correctly',
      () async {
        final childId = 'dose-crud-${DateTime.now().millisecondsSinceEpoch}';
        final child = Child(
          id: childId,
          fullName: 'Dose Child',
          dateOfBirth: DateTime(2023, 1, 1),
          sex: 'Female',
          createdAt: DateTime.now(),
        );
        await repo.registerChild(
          child: child,
          vaccines: MockData.vaccines,
          actor: _bhw,
        );
        final schedules = await repo.getSchedules(childId);
        final sched = schedules.first;

        // 1. Record vaccination
        final record = ImmunizationRecord(
          id: 'rec-test-1',
          childId: childId,
          vaccineId: sched.vaccineId,
          vaccineName: sched.vaccineName,
          scheduledDate: sched.scheduledDate,
          dateGiven: DateTime.now(),
          status: VaccineStatus.completed,
          createdAt: DateTime.now(),
        );
        await repo.recordVaccination(
          record: record,
          schedule: sched,
          actor: _nurse,
        );

        // 2. Update dose record
        final newDate = DateTime(2024, 1, 15);
        await repo.updateVaccinationRecord(
          childId: childId,
          scheduleId: sched.id,
          dateGiven: newDate,
          remarks: 'Batch #B123 given',
          reason: 'Wrong date encoded from paper card',
          actor: _nurse,
        );
        var currentScheds = await repo.getSchedules(childId);
        var updatedSched = currentScheds.firstWhere((s) => s.id == sched.id);
        expect(updatedSched.dateGiven, equals(newDate));
        expect(updatedSched.remarks, equals('Batch #B123 given'));

        // 3. Revert dose
        await repo.revertVaccination(
          childId: childId,
          scheduleId: sched.id,
          reason: 'Recorded on the wrong child',
          actor: _nurse,
        );
        currentScheds = await repo.getSchedules(childId);
        updatedSched = currentScheds.firstWhere((s) => s.id == sched.id);
        expect(updatedSched.dateGiven, isNull);
        expect(updatedSched.status, isNot(equals(VaccineStatus.completed)));

        // 4. Mark follow-up done
        await repo.markDefaulterFollowUpDone(
          childId: childId,
          scheduleId: sched.id,
          notes: 'Visited guardian at home',
        );
        currentScheds = await repo.getSchedules(childId);
        updatedSched = currentScheds.firstWhere((s) => s.id == sched.id);
        expect(updatedSched.remarks, contains('Visited guardian at home'));
      },
    );

    test(
      'multi-dose co-administration records all selected schedules in a single visit',
      () async {
        const childId = 'child-1';
        final initialScheds = await repo.getSchedules(childId);
        // Pentavalent dose 2 and OPV dose 2: two different series, both
        // pending, and dose 1 of each is already recorded for child-1.
        final pending = initialScheds
            .where((s) => s.vaccineId == 'v4' || s.vaccineId == 'v7')
            .toList();
        expect(pending.length, equals(2));
        expect(
          pending.every((s) => s.status != VaccineStatus.completed),
          isTrue,
        );

        // After dose 1 of each series (given Jul 28, 2024) and not in the future.
        final visitDate = DateTime(2024, 9, 1);
        for (final sched in pending) {
          final record = ImmunizationRecord(
            id: repo.generateId(),
            childId: childId,
            vaccineId: sched.vaccineId,
            vaccineName: sched.vaccineName,
            scheduledDate: sched.scheduledDate,
            dateGiven: visitDate,
            status: VaccineStatus.completed,
            recordedBy: 'bhw-1',
            remarks: 'Co-administered visit',
            createdAt: DateTime.now(),
          );
          await repo.recordVaccination(
            record: record,
            schedule: sched,
            actor: _nurse,
          );
        }

        final updatedScheds = await repo.getSchedules(childId);
        for (final sched in pending) {
          final found = updatedScheds.firstWhere((s) => s.id == sched.id);
          expect(found.status, equals(VaccineStatus.completed));
          expect(found.dateGiven, equals(visitDate));
        }
      },
    );
  });

  group('CsvExporter Tests', () {
    test('exportImmunizationRecords generates valid RFC 4180 CSV', () {
      final now = DateTime(2024, 6, 15);
      final records = [
        ImmunizationRecord(
          id: 'rec-1',
          childId: 'child-1',
          vaccineId: 'v1',
          vaccineName: 'BCG',
          scheduledDate: now,
          dateGiven: now,
          status: VaccineStatus.completed,
          recordedBy: 'Nurse Joy',
          remarks: 'Standard dose, left arm',
          createdAt: now,
        ),
      ];

      final csv = CsvExporter.exportImmunizationRecords(records, {
        'child-1': 'Santos, Baby Juan',
      });

      expect(
        csv,
        contains(
          'Record ID,Child Name,Vaccine,Scheduled Date,Date Given,Status,Sync Status,Remarks',
        ),
      );
      expect(csv, contains('"Santos, Baby Juan",BCG'));
      expect(csv, contains('Completed'));
      expect(csv, contains('"Standard dose, left arm"'));
    });

    test('exportBarangayCoverage formats coverage stats correctly', () {
      final barangays = [
        const Barangay(
          id: 'b1',
          name: 'Poblacion, Zone 1',
          municipality: 'Carcar City',
          municipalityId: 'mun-carcar',
          coveragePercent: 92.5,
          childCount: 150,
          assignedBhw: 'Maria Santos',
        ),
      ];

      final csv = CsvExporter.exportBarangayCoverage(barangays);
      expect(
        csv,
        contains(
          'Barangay ID,Barangay Name,Municipality,Target Coverage %,Current Coverage %',
        ),
      );
      expect(csv, contains('b1,"Poblacion, Zone 1",Carcar City,85%,92.5%'));
    });

    test('exportDefaulters formats defaulters correctly', () {
      final now = DateTime(2024, 6, 15);
      final defaulters = [
        DefaulterEntry(
          child: Child(
            id: 'c1',
            fullName: 'Dela Cruz, Baby Maria',
            dateOfBirth: now.subtract(const Duration(days: 120)),
            sex: 'Female',
            barangayName: 'Guadalupe',
            contactNumber: '09171234567',
            createdAt: now,
          ),
          missedSchedule: ImmunizationSchedule(
            id: 's1',
            childId: 'c1',
            vaccineId: 'v-penta1',
            vaccineName: 'Pentavalent 1',
            scheduledDate: now.subtract(const Duration(days: 45)),
            status: VaccineStatus.overdue,
          ),
          daysOverdue: 45,
        ),
      ];

      final csv = CsvExporter.exportDefaulters(defaulters);
      expect(
        csv,
        contains(
          'Child Name,Barangay,Contact Number,Missed Vaccine,Scheduled Date,Days Overdue',
        ),
      );
      expect(
        csv,
        contains('"Dela Cruz, Baby Maria",Guadalupe,09171234567,Pentavalent 1'),
      );
    });
  });

  group('AuthService Extended Tests', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    final authService = AuthService();

    test(
      'changePassword succeeds with correct current password and rejects invalid',
      () async {
        SharedPreferences.setMockInitialValues({});
        // Log in as demo parent
        final user = await authService.login(
          emailOrUsername: 'maria@email.com',
          password: MockData.demoPassword,
        );
        expect(user, isNotNull);

        // Attempt change with incorrect current password
        expect(
          () => authService.changePassword(
            currentPassword: 'wrong-password',
            newPassword: 'NewPassword123!',
          ),
          throwsException,
        );

        // Attempt change with correct current password
        await authService.changePassword(
          currentPassword: MockData.demoPassword,
          newPassword: 'NewPassword123!',
        );

        // Subsequent change with old password should fail
        expect(
          () => authService.changePassword(
            currentPassword: MockData.demoPassword,
            newPassword: 'AnotherPassword123!',
          ),
          throwsException,
        );

        // Subsequent change with new password should succeed
        await authService.changePassword(
          currentPassword: 'NewPassword123!',
          newPassword: MockData.demoPassword,
        );
      },
    );

    test('updateProfile updates user profile in mock data', () async {
      final currentUser = await authService.getCurrentUser();
      expect(currentUser, isNotNull);

      final updated = currentUser!.copyWith(
        fullName: 'Juan Updated Name',
        contactNumber: '09998887766',
      );

      final result = await authService.updateProfile(updated);
      expect(result.fullName, equals('Juan Updated Name'));
      expect(result.contactNumber, equals('09998887766'));

      final reloaded = await authService.getCurrentUser();
      expect(reloaded!.fullName, equals('Juan Updated Name'));
    });
  });

  group('LocationData Tests', () {
    test('Only Barangay Puyat exists — no other barangays', () {
      expect(LocationData.barangays.length, equals(1));
      expect(LocationData.barangays.first.name, equals('Barangay Puyat'));
      expect(LocationData.barangays.first.id, equals('brgy-mun-carmen-puyat'));
    });

    test('Only Carmen municipality exists — no other municipalities', () {
      expect(LocationData.municipalities.length, equals(1));
      expect(LocationData.municipalities.first.name, equals('Carmen'));
      expect(LocationData.municipalities.first.id, equals('mun-carmen'));
    });

    test('barangaysForMunicipality returns only Barangay Puyat for Carmen', () {
      final brgys = LocationData.barangaysForMunicipality('mun-carmen');
      expect(brgys.length, equals(1));
      expect(brgys.first.name, equals('Barangay Puyat'));
    });

    test('barangaysForMunicipality returns empty for unknown municipality', () {
      final brgys = LocationData.barangaysForMunicipality('mun-unknown');
      expect(brgys, isEmpty);
    });

    test(
      'DataRepository addPurok returns existing purok from fixed list',
      () async {
        final repo = DataRepository();
        final p = await repo.addPurok(
          barangayId: LocationData.defaultBarangayId,
          name: 'Purok 3',
        );
        // Should return the existing fixed Purok 3
        expect(p.name, equals('Purok 3'));
        expect(p.barangayId, equals(LocationData.defaultBarangayId));
      },
    );

    test(
      'DataRepository deductPurok always returns false — puroks are fixed',
      () async {
        final repo = DataRepository();
        final removed = await repo.deductPurok(
          'purok-${LocationData.defaultBarangayId}-1',
        );
        // Fixed puroks cannot be removed
        expect(removed, isFalse);
        // All 7 puroks still present
        expect(
          LocationData.puroksForBarangay(LocationData.defaultBarangayId).length,
          equals(7),
        );
      },
    );

    test(
      'Carmen is default municipality, Barangay Puyat is default barangay with 7 puroks',
      () {
        expect(LocationData.defaultMunicipalityId, equals('mun-carmen'));
        expect(LocationData.defaultMunicipality.name, equals('Carmen'));
        expect(LocationData.defaultMunicipality.isPrimary, isTrue);

        expect(LocationData.defaultBarangayId, equals('brgy-mun-carmen-puyat'));
        expect(LocationData.defaultBarangay.name, equals('Barangay Puyat'));
        expect(
          LocationData.defaultBarangay.municipalityId,
          equals('mun-carmen'),
        );

        final puyatPuroks = LocationData.puroksForBarangay(
          LocationData.defaultBarangayId,
        );
        expect(puyatPuroks.length, equals(7));
        for (var i = 1; i <= 7; i++) {
          expect(puyatPuroks.any((p) => p.name == 'Purok $i'), isTrue);
        }
      },
    );
  });
}
