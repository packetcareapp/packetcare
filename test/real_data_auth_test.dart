import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paket_care/config/app_config.dart';
import 'package:paket_care/config/constants.dart';
import 'package:paket_care/models/models.dart';
import 'package:paket_care/providers/providers.dart';
import 'package:paket_care/screens/auth/admin_otp_screen.dart';
import 'package:paket_care/screens/auth/auth_screens.dart';
import 'package:paket_care/services/admin_otp_service.dart';
import 'package:paket_care/services/auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAuth extends StateNotifier<AsyncValue<AppUser?>>
    implements AuthNotifier {
  _FakeAuth(super.state);
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _StubAdminOtpService extends AdminOtpService {
  @override
  Future<OtpRequestResult> requestCode(
    AppUser admin,
    OtpChannel channel, {
    DateTime? now,
  }) async {
    return OtpRequestResult(
      destination: 'p••••••••••••@gmail.com',
      expiresAt: DateTime(2026, 12, 11, 9, 5),
      demoCode: '123456',
    );
  }

  @override
  Future<bool> isSessionVerified() async => false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({
      AppConstants.onboardingCompleteKey: true,
    });
  });

  test(
    'default build disables mock mode and rejects demo login',
    skip: AppConfig.useMockData
        ? 'Requires default real-data mode (omit ENABLE_TEST_FIXTURES)'
        : false,
    () async {
    expect(AppConfig.useMockData, isFalse);
    expect(AppConfig.isDemoBuild, isFalse);

    final auth = AuthService();
    await expectLater(
      auth.login(
        emailOrUsername: 'packetcareapp@gmail.com',
        password: 'password123',
      ),
      throwsA(
        predicate((e) => e.toString().contains('not configured')),
      ),
    );
  });

  test(
    'resetPassword, updateProfile, and changePassword fail when unconfigured',
    skip: AppConfig.useMockData
        ? 'Requires default real-data mode (omit ENABLE_TEST_FIXTURES)'
        : false,
    () async {
      final auth = AuthService();
      final user = AppUser(
        id: 'u-1',
        fullName: 'Test User',
        email: 'test@example.com',
        role: UserRole.bhw,
        createdAt: DateTime(2026, 1, 1),
      );
      SharedPreferences.setMockInitialValues({
        AppConstants.currentUserKey: '{"id":"u-1","full_name":"Test User","email":"test@example.com","role":"bhw","status":"active","created_at":"2026-01-01T00:00:00.000"}',
      });

      await expectLater(
        auth.resetPassword('test@example.com'),
        throwsA(predicate((e) => e.toString().contains('not configured'))),
      );
      await expectLater(
        auth.updateProfile(user),
        throwsA(predicate((e) => e.toString().contains('not configured'))),
      );
      await expectLater(
        auth.changePassword(currentPassword: 'old', newPassword: 'newpassword1'),
        throwsA(predicate((e) => e.toString().contains('not configured'))),
      );
    },
  );

  test(
    'AdminOtpService rejects unconfigured server without demo code',
    skip: AppConfig.useMockData
        ? 'Requires default real-data mode (omit ENABLE_TEST_FIXTURES)'
        : false,
    () async {
    final otp = AdminOtpService();
    final admin = AppUser(
      id: 'admin-1',
      fullName: 'Admin',
      email: 'packetcareapp@gmail.com',
      role: UserRole.admin,
      createdAt: DateTime(2026, 1, 1),
    );

    await expectLater(
      otp.requestCode(admin, OtpChannel.email),
      throwsA(
        isA<OtpException>().having(
          (e) => e.message,
          'message',
          contains('not configured'),
        ),
      ),
    );
  });

  testWidgets('LoginScreen does not display demo build banner', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: LoginScreen())),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Demo build'), findsNothing);
    expect(find.textContaining('sample data'), findsNothing);
  });

  testWidgets('AdminOtpScreen never exposes demo OTP copy in UI', (
    tester,
  ) async {
    final admin = AppUser(
      id: 'admin-1',
      fullName: 'Admin',
      email: 'packetcareapp@gmail.com',
      role: UserRole.admin,
      createdAt: DateTime(2026, 1, 1),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith(
            (ref) => _FakeAuth(AsyncValue.data(admin)),
          ),
          adminOtpServiceProvider.overrideWithValue(_StubAdminOtpService()),
        ],
        child: const MaterialApp(home: AdminOtpScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Send code'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Demo build'), findsNothing);
    expect(find.textContaining('Code:'), findsNothing);
    expect(find.textContaining('123456'), findsNothing);
  });
}
