import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paket_care/config/constants.dart';
import 'package:paket_care/config/immunization_program.dart';
import 'package:paket_care/data/mock/mock_data.dart';
import 'package:paket_care/models/models.dart';
import 'package:paket_care/router/app_router.dart';
import 'package:paket_care/services/auth_service.dart';
import 'package:paket_care/services/immunization_schedule_service.dart';
import 'package:paket_care/screens/nurse/nurse_screens.dart';
import 'package:paket_care/screens/nurse/nurse_screens.dart';
import 'package:paket_care/widgets/immunization_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

AppUser _user(UserRole role) =>
    MockData.users.firstWhere((u) => u.role == role);

AppUser get _parent => _user(UserRole.parent);
AppUser get _bhw => _user(UserRole.bhw);
AppUser get _nurse => _user(UserRole.nurse);

int _seq = 0;

Child _newChild({DateTime? dob}) => Child(
  id: 'cim-${DateTime.now().microsecondsSinceEpoch}-${_seq++}',
  parentId: 'user-parent-1',
  fullName: 'Module Test Child',
  dateOfBirth: dob ?? DateTime.now().subtract(const Duration(days: 400)),
  sex: 'Female',
  barangayId: 'brgy-mun-carmen-puyat',
  address: 'Purok 3, Barangay Puyat',
  motherName: 'Rosa Cruz',
  fatherName: 'Pedro Cruz',
  birthHeightCm: 50,
  birthWeightKg: 3.2,
  healthCenter: 'Barangay Puyat Health Station',
  familyNumber: 'PUY-0099',
  createdAt: DateTime.now(),
);

ImmunizationRecord _record(
  DataRepository repo,
  ImmunizationSchedule s,
  DateTime dateGiven,
) => ImmunizationRecord(
  id: repo.generateId(),
  childId: s.childId,
  vaccineId: s.vaccineId,
  vaccineName: s.vaccineName,
  scheduledDate: s.scheduledDate,
  dateGiven: dateGiven,
  status: VaccineStatus.completed,
  createdAt: DateTime.now(),
);

ImmunizationSchedule _dose(List<ImmunizationSchedule> list, String vaccineId) =>
    list.firstWhere((s) => s.vaccineId == vaccineId);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('Configurable immunization program (DOH card)', () {
    const program = ImmunizationProgram.current;

    test('visit columns match the card', () {
      expect(program.visits.map((v) => v.label).toList(), [
        'At Birth',
        '1st Visit',
        '2nd Visit',
        '3rd Visit',
        '4th Visit',
        '5th Visit',
      ]);
      expect(program.visits.map((v) => v.ageLabel).toList(), [
        'At birth',
        '1½ months',
        '2½ months',
        '3½ months',
        '9 months',
        '1 year',
      ]);
    });

    test('dose structure per vaccine matches the card', () {
      Map<String, List<String>> visitsByVaccine() => {
        for (final v in program.vaccines) v.code: v.visitKeys,
      };
      expect(visitsByVaccine(), {
        'BCG': ['birth'],
        'Hepatitis B': ['birth'],
        'Pentavalent': ['visit1', 'visit2', 'visit3'],
        'OPV': ['visit1', 'visit2', 'visit3'],
        'IPV': ['visit3', 'visit4'],
        'PCV': ['visit1', 'visit2', 'visit3'],
        'MMR': ['visit4', 'visit5'],
      });
    });

    test('catalog has one entry per dose (15) with stable ids', () {
      final catalog = program.buildCatalog();
      expect(catalog.length, 15);
      expect(catalog.map((v) => v.id).toSet().length, 15);
      final ipv2 = catalog.firstWhere((v) => v.id == 'v14');
      expect(ipv2.vaccineName, 'IPV');
      expect(ipv2.doseNumber, 2);
      expect(ipv2.ageInDays, 270);
      final mmr2 = catalog.firstWhere((v) => v.id == 'v15');
      expect(mmr2.doseNumber, 2);
      expect(mmr2.ageInDays, 365);
    });

    test('"Doses" column label', () {
      expect(
        program.doseScheduleLabel(program.vaccineByCode('Pentavalent')!),
        '1½ months, 2½ months & 3½ months',
      );
      expect(
        program.doseScheduleLabel(program.vaccineByCode('MMR')!),
        '9 months & 1 year',
      );
    });

    test('expected visit dates are derived from date of birth', () {
      final dob = DateTime(2026, 1, 1);
      final schedules = ImmunizationScheduleService.generateSchedules(
        childId: 'x',
        dateOfBirth: dob,
        vaccines: program.buildCatalog(),
      );
      expect(_dose(schedules, 'v1').scheduledDate, dob);
      expect(_dose(schedules, 'v3').scheduledDate, DateTime(2026, 2, 12));
      expect(_dose(schedules, 'v15').scheduledDate, DateTime(2027, 1, 1));
    });
  });

  group('Status rules', () {
    final today = DateTime(2026, 11, 11);
    VaccineStatus at(int daysFromToday) =>
        ImmunizationScheduleService.computeStatus(
          today.add(Duration(days: daysFromToday)),
          today,
        );

    test('upcoming before the scheduled date', () {
      expect(at(1), VaccineStatus.upcoming);
      expect(at(30), VaccineStatus.upcoming);
    });
    test('due from the scheduled date through the 7-day window', () {
      expect(at(0), VaccineStatus.due);
      expect(at(-AppConstants.dueWindowDays), VaccineStatus.due);
    });
    test('overdue after the window', () {
      expect(at(-AppConstants.dueWindowDays - 1), VaccineStatus.overdue);
    });
    test('completed wins over dates', () {
      expect(
        ImmunizationScheduleService.computeStatus(
          today.subtract(const Duration(days: 90)),
          today,
          completed: true,
        ),
        VaccineStatus.completed,
      );
    });
  });

  group('Permission matrix (spec §4)', () {
    const matrix = <ImmunizationAction, Map<UserRole, bool>>{
      ImmunizationAction.viewChild: {
        UserRole.parent: true,
        UserRole.bhw: true,
        UserRole.nurse: true,
      },
      ImmunizationAction.createChild: {
        UserRole.parent: false,
        UserRole.bhw: true,
        UserRole.nurse: false,
      },
      ImmunizationAction.updateChild: {
        UserRole.parent: false,
        UserRole.bhw: true,
        UserRole.nurse: false,
      },
      ImmunizationAction.deleteChild: {
        UserRole.parent: false,
        UserRole.bhw: false,
        UserRole.nurse: false,
      },
      ImmunizationAction.viewRecord: {
        UserRole.parent: true,
        UserRole.bhw: true,
        UserRole.nurse: true,
      },
      ImmunizationAction.createInitialRecord: {
        UserRole.parent: false,
        UserRole.bhw: true,
        UserRole.nurse: false,
      },
      ImmunizationAction.recordAdministration: {
        UserRole.parent: false,
        UserRole.bhw: false,
        UserRole.nurse: true,
      },
      ImmunizationAction.amendVaccination: {
        UserRole.parent: false,
        UserRole.bhw: false,
        UserRole.nurse: true,
      },
      ImmunizationAction.viewSchedule: {
        UserRole.parent: true,
        UserRole.bhw: true,
        UserRole.nurse: true,
      },
    };

    matrix.forEach((action, expected) {
      expected.forEach((role, allowed) {
        test('${role.name} ${allowed ? 'can' : 'cannot'} ${action.name}', () {
          expect(ImmunizationPermissions.can(role, action), allowed);
        });
      });
    });

    test('admin has no clinical write access', () {
      for (final a in [
        ImmunizationAction.createChild,
        ImmunizationAction.updateChild,
        ImmunizationAction.deleteChild,
        ImmunizationAction.createInitialRecord,
        ImmunizationAction.recordAdministration,
        ImmunizationAction.amendVaccination,
      ]) {
        expect(ImmunizationPermissions.can(UserRole.admin, a), isFalse);
      }
    });

    test('parents can only view their own children', () {
      final own = _newChild();
      final other = Child(
        id: 'someone-else',
        parentId: 'another-parent',
        fullName: 'Other',
        dateOfBirth: DateTime(2026, 1, 1),
        sex: 'Male',
        createdAt: DateTime.now(),
      );
      expect(ImmunizationPermissions.canViewChild(_parent, own), isTrue);
      expect(ImmunizationPermissions.canViewChild(_parent, other), isFalse);
      expect(ImmunizationPermissions.canViewChild(_nurse, other), isTrue);
    });
  });

  group('Repository enforces roles (not just hidden buttons)', () {
    final repo = DataRepository();

    for (final role in [UserRole.parent, UserRole.nurse, UserRole.admin]) {
      test('${role.name} cannot register a child', () async {
        await expectLater(
          repo.registerChild(
            child: _newChild(),
            vaccines: MockData.vaccines,
            actor: _user(role),
          ),
          throwsA(isA<PermissionDeniedException>()),
        );
      });
    }

    test('nurse cannot update child demographics', () async {
      final child = _newChild();
      await repo.registerChild(
        child: child,
        vaccines: MockData.vaccines,
        actor: _bhw,
      );
      await expectLater(
        repo.updateChild(child.copyWith(fullName: 'X'), actor: _nurse),
        throwsA(isA<PermissionDeniedException>()),
      );
    });

    for (final role in [UserRole.parent, UserRole.bhw, UserRole.admin]) {
      test('${role.name} cannot record vaccine administration', () async {
        final child = _newChild();
        await repo.registerChild(
          child: child,
          vaccines: MockData.vaccines,
          actor: _bhw,
        );
        final bcg = _dose(await repo.getSchedules(child.id), 'v1');
        await expectLater(
          repo.recordVaccination(
            record: _record(repo, bcg, child.dateOfBirth),
            schedule: bcg,
            actor: _user(role),
          ),
          throwsA(isA<PermissionDeniedException>()),
        );
      });
    }

    test('BHW registration stores all card fields and the dose rows', () async {
      final child = _newChild();
      await repo.registerChild(
        child: child,
        vaccines: MockData.vaccines,
        actor: _bhw,
      );
      final stored = (await repo.getChild(child.id))!;
      expect(stored.motherName, 'Rosa Cruz');
      expect(stored.fatherName, 'Pedro Cruz');
      expect(stored.birthHeightCm, 50);
      expect(stored.birthWeightKg, 3.2);
      expect(stored.healthCenter, 'Barangay Puyat Health Station');
      expect(stored.familyNumber, 'PUY-0099');
      expect(stored.address, 'Purok 3, Barangay Puyat');
      expect((await repo.getSchedules(child.id)).length, 15);
    });
  });

  group('Dose validation (spec §6.2)', () {
    final repo = DataRepository();

    Future<(Child, List<ImmunizationSchedule>)> registered() async {
      final child = _newChild();
      await repo.registerChild(
        child: child,
        vaccines: MockData.vaccines,
        actor: _bhw,
      );
      return (child, await repo.getSchedules(child.id));
    }

    test('future vaccination database error becomes a friendly message', () {
      final message = friendlyError(
        Exception(
          'PostgrestException(message: Vaccination date cannot be in the future, code: P0001, details: hint null)',
        ),
      );
      expect(message, 'The vaccination date cannot be in the future.');
    });

    test('nurse records a dose; the record and history update', () async {
      final (child, list) = await registered();
      final bcg = _dose(list, 'v1');
      await repo.recordVaccination(
        record: _record(repo, bcg, child.dateOfBirth),
        schedule: bcg,
        actor: _nurse,
      );
      final after = _dose(await repo.getSchedules(child.id), 'v1');
      expect(after.status, VaccineStatus.completed);
      expect(after.dateGiven, child.dateOfBirth);
      final rec = MockData.records.lastWhere((r) => r.childId == child.id);
      expect(rec.recordedBy, _nurse.id);
    });

    test('rejects a future vaccination date', () async {
      final (_, list) = await registered();
      final bcg = _dose(list, 'v1');
      await expectLater(
        repo.recordVaccination(
          record: _record(
            repo,
            bcg,
            DateTime.now().add(const Duration(days: 2)),
          ),
          schedule: bcg,
          actor: _nurse,
        ),
        throwsA(isA<VaccinationValidationException>()),
      );
    });

    test('rejects a date before the date of birth', () async {
      final (child, list) = await registered();
      final bcg = _dose(list, 'v1');
      await expectLater(
        repo.recordVaccination(
          record: _record(
            repo,
            bcg,
            child.dateOfBirth.subtract(const Duration(days: 1)),
          ),
          schedule: bcg,
          actor: _nurse,
        ),
        throwsA(isA<VaccinationValidationException>()),
      );
    });

    test('prevents a duplicate entry for the same dose', () async {
      final (child, list) = await registered();
      final bcg = _dose(list, 'v1');
      await repo.recordVaccination(
        record: _record(repo, bcg, child.dateOfBirth),
        schedule: bcg,
        actor: _nurse,
      );
      await expectLater(
        repo.recordVaccination(
          record: _record(repo, bcg, child.dateOfBirth),
          schedule: bcg,
          actor: _nurse,
        ),
        throwsA(
          isA<VaccinationValidationException>().having(
            (e) => e.message,
            'message',
            contains('already recorded'),
          ),
        ),
      );
    });

    test('dose 2 cannot be recorded before dose 1', () async {
      final (child, list) = await registered();
      final penta2 = _dose(list, 'v4');
      await expectLater(
        repo.recordVaccination(
          record: _record(
            repo,
            penta2,
            child.dateOfBirth.add(const Duration(days: 80)),
          ),
          schedule: penta2,
          actor: _nurse,
        ),
        throwsA(isA<VaccinationValidationException>()),
      );
    });

    test('dose 2 must be dated after dose 1', () async {
      final (child, list) = await registered();
      final penta1 = _dose(list, 'v3');
      final d1 = child.dateOfBirth.add(const Duration(days: 45));
      await repo.recordVaccination(
        record: _record(repo, penta1, d1),
        schedule: penta1,
        actor: _nurse,
      );
      final penta2 = _dose(await repo.getSchedules(child.id), 'v4');
      await expectLater(
        repo.recordVaccination(
          record: _record(repo, penta2, d1),
          schedule: penta2,
          actor: _nurse,
        ),
        throwsA(isA<VaccinationValidationException>()),
      );
    });

    test('vaccine must match the selected dose', () async {
      final (child, list) = await registered();
      final bcg = _dose(list, 'v1');
      final hepB = _dose(list, 'v2');
      await expectLater(
        repo.recordVaccination(
          record: _record(repo, hepB, child.dateOfBirth),
          schedule: bcg,
          actor: _nurse,
        ),
        throwsA(isA<VaccinationValidationException>()),
      );
    });
  });

  group('Corrections and audit trail (spec §4*, §6.5)', () {
    final repo = DataRepository();

    Future<(Child, ImmunizationSchedule)> withBcgGiven() async {
      final child = _newChild();
      await repo.registerChild(
        child: child,
        vaccines: MockData.vaccines,
        actor: _bhw,
      );
      final bcg = _dose(await repo.getSchedules(child.id), 'v1');
      await repo.recordVaccination(
        record: _record(repo, bcg, child.dateOfBirth),
        schedule: bcg,
        actor: _nurse,
      );
      return (child, bcg);
    }

    test('correction requires a reason', () async {
      final (child, bcg) = await withBcgGiven();
      await expectLater(
        repo.updateVaccinationRecord(
          childId: child.id,
          scheduleId: bcg.id,
          dateGiven: child.dateOfBirth.add(const Duration(days: 1)),
          reason: '   ',
          actor: _nurse,
        ),
        throwsA(isA<VaccinationValidationException>()),
      );
    });

    test('BHW cannot correct a vaccination entry', () async {
      final (child, bcg) = await withBcgGiven();
      await expectLater(
        repo.updateVaccinationRecord(
          childId: child.id,
          scheduleId: bcg.id,
          dateGiven: child.dateOfBirth,
          reason: 'x',
          actor: _bhw,
        ),
        throwsA(isA<PermissionDeniedException>()),
      );
    });

    test(
      'correction stores user, timestamp, reason and before/after',
      () async {
        final (child, bcg) = await withBcgGiven();
        final newDate = child.dateOfBirth.add(const Duration(days: 1));
        await repo.updateVaccinationRecord(
          childId: child.id,
          scheduleId: bcg.id,
          dateGiven: newDate,
          remarks: 'Left arm',
          reason: 'Encoded wrong day',
          actor: _nurse,
        );
        final audit = await repo.getAmendments(child.id);
        expect(audit, hasLength(1));
        final a = audit.single;
        expect(a.action, AmendmentAction.correction);
        expect(a.amendedBy, _nurse.id);
        expect(a.reason, 'Encoded wrong day');
        expect(a.previousDateGiven, child.dateOfBirth);
        expect(a.newDateGiven, newDate);
        expect(a.newRemarks, 'Left arm');
        expect(DateTime.now().difference(a.amendedAt).inMinutes, lessThan(1));
      },
    );

    test('reversal voids the entry instead of deleting it', () async {
      final (child, bcg) = await withBcgGiven();
      await repo.revertVaccination(
        childId: child.id,
        scheduleId: bcg.id,
        reason: 'Wrong child',
        actor: _nurse,
      );
      final after = _dose(await repo.getSchedules(child.id), 'v1');
      expect(after.status, isNot(VaccineStatus.completed));
      expect(after.dateGiven, isNull);

      final kept = MockData.records.where(
        (r) => r.childId == child.id && r.vaccineId == 'v1',
      );
      expect(kept, hasLength(1));
      expect(kept.single.isVoided, isTrue);
      expect(kept.single.voidReason, 'Wrong child');

      final audit = await repo.getAmendments(child.id);
      expect(audit.single.action, AmendmentAction.reversal);

      // The dose can be recorded again after a reversal.
      await repo.recordVaccination(
        record: _record(repo, after, child.dateOfBirth),
        schedule: after,
        actor: _nurse,
      );
      expect(
        _dose(await repo.getSchedules(child.id), 'v1').status,
        VaccineStatus.completed,
      );
    });

    test('cannot reverse dose 1 while dose 2 is recorded', () async {
      final child = _newChild();
      await repo.registerChild(
        child: child,
        vaccines: MockData.vaccines,
        actor: _bhw,
      );
      var list = await repo.getSchedules(child.id);
      final p1 = _dose(list, 'v3');
      await repo.recordVaccination(
        record: _record(
          repo,
          p1,
          child.dateOfBirth.add(const Duration(days: 42)),
        ),
        schedule: p1,
        actor: _nurse,
      );
      list = await repo.getSchedules(child.id);
      final p2 = _dose(list, 'v4');
      await repo.recordVaccination(
        record: _record(
          repo,
          p2,
          child.dateOfBirth.add(const Duration(days: 72)),
        ),
        schedule: p2,
        actor: _nurse,
      );
      await expectLater(
        repo.revertVaccination(
          childId: child.id,
          scheduleId: p1.id,
          reason: 'test',
          actor: _nurse,
        ),
        throwsA(isA<VaccinationValidationException>()),
      );
    });
  });

  test('older stored records gain the new IPV/MMR second doses', () async {
    final repo = DataRepository();
    final child = _newChild();
    await repo.registerChild(
      child: child,
      vaccines: MockData.vaccines
          .where((v) => v.id != 'v14' && v.id != 'v15')
          .toList(),
      actor: _bhw,
    );
    final list = await repo.getSchedules(child.id);
    expect(list.map((s) => s.vaccineId), containsAll(['v14', 'v15']));
  });

  group('Model serialization', () {
    test('Child round-trips the registration fields', () {
      final c = _newChild();
      final back = Child.fromJson(c.toJson());
      expect(back.motherName, c.motherName);
      expect(back.fatherName, c.fatherName);
      expect(back.birthHeightCm, c.birthHeightCm);
      expect(back.birthWeightKg, c.birthWeightKg);
      expect(back.healthCenter, c.healthCenter);
      expect(back.familyNumber, c.familyNumber);
      expect(back.address, c.address);
    });

    test('Child.fromJson accepts numeric strings from Postgres NUMERIC', () {
      final json = _newChild().toJson()
        ..['birth_height_cm'] = '51.50'
        ..['birth_weight_kg'] = '3.100';
      final c = Child.fromJson(json);
      expect(c.birthHeightCm, 51.5);
      expect(c.birthWeightKg, 3.1);
    });

    test('VaccinationAmendment round-trips', () {
      final a = VaccinationAmendment(
        id: 'a1',
        childId: 'c1',
        scheduleId: 's1',
        vaccineId: 'v1',
        action: AmendmentAction.reversal,
        previousDateGiven: DateTime(2026, 1, 2),
        reason: 'r',
        amendedBy: 'u',
        amendedAt: DateTime(2026, 1, 3, 4, 5),
      );
      final b = VaccinationAmendment.fromJson(a.toJson());
      expect(b.action, AmendmentAction.reversal);
      expect(b.previousDateGiven, DateTime(2026, 1, 2));
      expect(b.amendedAt, DateTime(2026, 1, 3, 4, 5));
    });
  });

  group('Role routing', () {
    test('each role stays inside its own route tree', () {
      expect(guardRoleRoute(UserRole.nurse, '/bhw/children'), '/nurse');
      expect(guardRoleRoute(UserRole.nurse, '/admin'), '/nurse');
      expect(guardRoleRoute(UserRole.bhw, '/nurse/record-vaccination'), '/bhw');
      expect(guardRoleRoute(UserRole.parent, '/nurse/child/x'), '/parent');
      expect(guardRoleRoute(UserRole.admin, '/nurse'), '/admin');
      expect(guardRoleRoute(UserRole.nurse, '/nurse/child/x'), isNull);
      expect(guardRoleRoute(UserRole.parent, '/parent/child/x'), isNull);
    });
  });

  group('Immunization widgets', () {
    final child = _newChild(dob: DateTime(2026, 1, 1));
    final vaccines = ImmunizationProgram.current.buildCatalog();
    final schedules =
        ImmunizationScheduleService.generateSchedules(
              childId: child.id,
              dateOfBirth: child.dateOfBirth,
              vaccines: vaccines,
            )
            .map(
              (s) => s.vaccineId == 'v1'
                  ? s.copyWith(
                      status: VaccineStatus.completed,
                      dateGiven: DateTime(2026, 1, 1),
                    )
                  : s,
            )
            .toList();

    Widget wrap(Widget w) => MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: w)),
    );

    testWidgets('parent grid shows vaccines and visit columns', (tester) async {
      await tester.pumpWidget(
        wrap(
          ParentVisitScheduleGrid(
            child: child,
            schedules: schedules,
            vaccines: vaccines,
          ),
        ),
      );
      expect(find.text('Bakuna'), findsOneWidget);
      expect(find.text('At Birth'), findsOneWidget);
      expect(find.text('5th Visit'), findsOneWidget);
      expect(
        find.text('Measles, Mumps, Rubella Vaccine (MMR)'),
        findsOneWidget,
      );
      expect(find.text('Tuberculosis (TB)'), findsOneWidget);
      // 15 doses plotted, one completed.
      expect(find.byIcon(Icons.check_rounded), findsNWidgets(2)); // + legend
    });

    testWidgets('record card is read-only without a tap handler', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(ImmunizationRecordCard(schedules: schedules, vaccines: vaccines)),
      );
      expect(find.text('Pentavalent Vaccine (DPT-Hep B-HIB)'), findsOneWidget);
      expect(find.text('01/01/26'), findsOneWidget); // BCG Petsa ng bakuna
      final inkWells = tester.widgetList<InkWell>(find.byType(InkWell));
      expect(inkWells.every((w) => w.onTap == null), isTrue);
    });

    testWidgets('nurse can tap a dose slot', (tester) async {
      ImmunizationSchedule? tapped;
      await tester.pumpWidget(
        wrap(
          ImmunizationRecordCard(
            schedules: schedules,
            vaccines: vaccines,
            onDoseTap: (s) => tapped = s,
          ),
        ),
      );
      await tester.tap(find.text('01/01/26'));
      expect(tapped?.vaccineId, 'v1');
    });
  });
}
