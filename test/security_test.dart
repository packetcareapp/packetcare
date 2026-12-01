import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paket_care/config/constants.dart';
import 'package:paket_care/data/locations/location_data.dart';
import 'package:paket_care/data/mock/mock_data.dart';
import 'package:paket_care/models/models.dart';
import 'package:paket_care/providers/providers.dart';
import 'package:paket_care/router/app_router.dart';
import 'package:paket_care/screens/auth/admin_otp_screen.dart';
import 'package:paket_care/services/admin_otp_service.dart';
import 'package:paket_care/services/auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

AppUser _user(UserRole r) => MockData.users.firstWhere((u) => u.role == r);

class _MockAuth extends StateNotifier<AsyncValue<AppUser?>>
    implements AuthNotifier {
  _MockAuth(super.state);
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('Admin one-time code (demo build rules mirror the server)', () {
    final admin = _user(UserRole.admin);
    final t0 = DateTime(2026, 11, 12, 9);

    test('issues a 6-digit code to a masked destination', () async {
      final s = AdminOtpService();
      final r = await s.requestCode(admin, OtpChannel.sms, now: t0);
      expect(r.demoCode, matches(RegExp(r'^\d{6}$')));
      expect(r.destination, endsWith(admin.contactNumber!.substring(7)));
      expect(r.destination, isNot(contains(admin.contactNumber!)));
      expect(r.expiresAt, t0.add(AdminOtpService.validFor));
    });

    test('correct code verifies once (single use)', () async {
      final s = AdminOtpService();
      final r = await s.requestCode(admin, OtpChannel.email, now: t0);
      expect(await s.verify(r.demoCode!, now: t0), isTrue);
      await expectLater(
        s.verify(r.demoCode!, now: t0),
        throwsA(isA<OtpException>()),
      );
    });

    test('wrong codes are counted and lock after 5 attempts', () async {
      final s = AdminOtpService();
      final r = await s.requestCode(admin, OtpChannel.sms, now: t0);
      final wrong = r.demoCode == '000000' ? '111111' : '000000';
      for (var i = 0; i < AdminOtpService.maxAttempts; i++) {
        expect(await s.verify(wrong, now: t0), isFalse);
      }
      await expectLater(
        s.verify(r.demoCode!, now: t0),
        throwsA(
          isA<OtpException>().having((e) => e.message, 'm', contains('Too many')),
        ),
      );
    });

    test('expired code is rejected', () async {
      final s = AdminOtpService();
      final r = await s.requestCode(admin, OtpChannel.sms, now: t0);
      await expectLater(
        s.verify(
          r.demoCode!,
          now: t0.add(AdminOtpService.validFor + const Duration(seconds: 1)),
        ),
        throwsA(isA<OtpException>()),
      );
    });

    test('resend waits 30 seconds and replaces the old code', () async {
      final s = AdminOtpService();
      final first = await s.requestCode(admin, OtpChannel.sms, now: t0);
      await expectLater(
        s.requestCode(
          admin,
          OtpChannel.sms,
          now: t0.add(const Duration(seconds: 10)),
        ),
        throwsA(isA<OtpException>()),
      );
      final t1 = t0.add(const Duration(seconds: 31));
      final second = await s.requestCode(admin, OtpChannel.sms, now: t1);
      if (first.demoCode != second.demoCode) {
        expect(await s.verify(first.demoCode!, now: t1), isFalse);
      }
      expect(await s.verify(second.demoCode!, now: t1), isTrue);
    });

    test('rejects malformed input before checking', () async {
      final s = AdminOtpService();
      await s.requestCode(admin, OtpChannel.sms, now: t0);
      await expectLater(s.verify('12ab'), throwsA(isA<OtpException>()));
    });

    test('masking', () {
      expect(AdminOtpService.maskPhone('09171234567'), '•••••••4567');
      expect(AdminOtpService.maskEmail('admin@paketcare.gov'), 'a••••@paketcare.gov');
    });
  });

  group('Login no longer has demo shortcuts', () {
    final auth = AuthService();

    test('role keywords do not sign in', () async {
      // ('admin' itself is the admin's real username, so it is not listed.)
      for (final q in ['bhw', 'parent', 'nurse', 'xadminx', 'ana', 'maria']) {
        await expectLater(
          auth.login(emailOrUsername: q, password: MockData.demoPassword),
          throwsA(isA<Exception>()),
          reason: q,
        );
      }
    });

    test('exact email and password sign in', () async {
      final u = await auth.login(
        emailOrUsername: 'NURSE@paketcare.gov',
        password: MockData.demoPassword,
      );
      expect(u.role, UserRole.nurse);
    });

    test('wrong password is rejected with a generic message', () async {
      await expectLater(
        auth.login(emailOrUsername: 'maria@email.com', password: 'nope'),
        throwsA(
          predicate((e) => e.toString().contains('Invalid email/username')),
        ),
      );
    });
  });

  group('Account approval', () {
    final auth = AuthService();
    final purok = LocationData.puroksForBarangay(
      LocationData.defaultBarangayId,
    ).first.id;

    test('self-registered BHW is pending and cannot sign in', () async {
      final u = await auth.register(
        fullName: 'Pending Worker',
        contactNumber: '09170000001',
        emailOrUsername: 'pending.bhw@email.com',
        password: 'Secret123!',
        role: UserRole.bhw,
        barangayId: LocationData.defaultBarangayId,
        purokId: purok,
      );
      expect(u.status, AccountStatus.pending);
      expect(await auth.getCurrentUser(), isNull, reason: 'not signed in');
      await expectLater(
        auth.login(
          emailOrUsername: 'pending.bhw@email.com',
          password: 'Secret123!',
        ),
        throwsA(predicate((e) => e.toString().contains('awaiting approval'))),
      );
    });

    test('nobody can self-register as a nurse', () async {
      await expectLater(
        auth.register(
          fullName: 'Fake Nurse',
          contactNumber: '09170000002',
          emailOrUsername: 'fake.nurse@email.com',
          password: 'Secret123!',
          role: UserRole.nurse,
          barangayId: LocationData.defaultBarangayId,
          purokId: purok,
        ),
        throwsA(isA<Exception>()),
      );
    });

    test('admin-created nurse is active and keeps the admin signed in', () async {
      final admin = await auth.login(
        emailOrUsername: 'packetcareapp@gmail.com',
        password: MockData.demoPassword,
      );
      final u = await auth.register(
        fullName: 'New Nurse',
        contactNumber: '09170000003',
        emailOrUsername: 'new.nurse@email.com',
        password: 'Secret123!',
        role: UserRole.nurse,
        barangayId: LocationData.defaultBarangayId,
        purokId: purok,
        createdByAdmin: true,
      );
      expect(u.status, AccountStatus.active);
      expect((await auth.getCurrentUser())?.id, admin.id);
      // The new account signs in with the password it was given.
      final signedIn = await auth.login(
        emailOrUsername: 'new.nurse@email.com',
        password: 'Secret123!',
      );
      expect(signedIn.role, UserRole.nurse);
    });
  });

  group('Admin route gate', () {
    Future<ProviderContainer> pumpAs(
      WidgetTester tester,
      UserRole role, {
      bool verified = false,
    }) async {
      SharedPreferences.setMockInitialValues({
        AppConstants.onboardingCompleteKey: true,
      });
      final container = ProviderContainer(
        overrides: [
          authStateProvider.overrideWith(
            (ref) => _MockAuth(AsyncValue.data(_user(role))),
          ),
        ],
      );
      container.read(adminOtpVerifiedProvider.notifier).state = verified;
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            routerConfig: container.read(routerProvider),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return container;
    }

    testWidgets('unverified admin can only reach the code screen', (
      tester,
    ) async {
      final c = await pumpAs(tester, UserRole.admin);
      expect(find.byType(AdminOtpScreen), findsOneWidget);
      c.read(routerProvider).go('/admin/users');
      await tester.pumpAndSettle();
      expect(find.byType(AdminOtpScreen), findsOneWidget);
    });

    testWidgets('demo build: send, enter code, reach the dashboard', (
      tester,
    ) async {
      final c = await pumpAs(tester, UserRole.admin);
      await tester.tap(find.text('Send code'));
      await tester.pumpAndSettle();
      final code = RegExp(r'Code: (\d{6})')
          .firstMatch(
            tester
                .widgetList<Text>(find.byType(Text))
                .map((t) => t.data ?? '')
                .firstWhere((s) => s.contains('Code: ')),
          )!
          .group(1)!;
      await tester.enterText(find.byKey(const Key('otp-code-field')), code);
      await tester.pumpAndSettle();
      expect(c.read(adminOtpVerifiedProvider), isTrue);
      expect(find.byType(AdminOtpScreen), findsNothing);
    });

    testWidgets('other roles never see the code screen', (tester) async {
      await pumpAs(tester, UserRole.nurse);
      expect(find.byType(AdminOtpScreen), findsNothing);
    });
  });
}
