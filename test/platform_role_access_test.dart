import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paket_care/config/app_config.dart';
import 'package:paket_care/config/constants.dart';
import 'package:paket_care/data/mock/mock_data.dart';
import 'package:paket_care/providers/providers.dart';
import 'package:paket_care/screens/auth/auth_screens.dart';
import 'package:paket_care/services/auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('role access is limited to the intended platform', () {
    expect(
      UserRole.values.every(
        (role) =>
            isRoleAllowedForPlatform(role, isWebPlatform: true) ==
            (role != UserRole.parent),
      ),
      isTrue,
    );
    expect(
      UserRole.values.every(
        (role) =>
            isRoleAllowedForPlatform(role, isWebPlatform: false) ==
            (role == UserRole.parent),
      ),
      isTrue,
    );
  });

  group('fixture authentication', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test(
      'denies every wrong-platform login without persisting the account',
      skip: !AppConfig.useMockData
          ? 'Requires test fixtures (ENABLE_TEST_FIXTURES=true)'
          : false,
      () async {
        final cases = [
          (role: UserRole.parent, isWeb: true),
          (role: UserRole.bhw, isWeb: false),
          (role: UserRole.nurse, isWeb: false),
          (role: UserRole.admin, isWeb: false),
        ];

        for (final entry in cases) {
          final account = MockData.users.firstWhere(
            (user) => user.role == entry.role,
          );
          await expectLater(
            AuthService(isWebPlatform: entry.isWeb).login(
              emailOrUsername: account.email ?? account.username!,
              password: MockData.demoPassword,
            ),
            throwsA(isA<PlatformRoleAccessException>()),
            reason: '${entry.role} on ${entry.isWeb ? 'web' : 'mobile'}',
          );
          final prefs = await SharedPreferences.getInstance();
          expect(
            prefs.getString(AppConstants.currentUserKey),
            isNull,
            reason: '${entry.role} must not be cached after rejection',
          );
        }
      },
    );

    test(
      'allows parent mobile and staff web sign-in',
      skip: !AppConfig.useMockData
          ? 'Requires test fixtures (ENABLE_TEST_FIXTURES=true)'
          : false,
      () async {
        for (final entry in [
          (role: UserRole.parent, isWeb: false),
          (role: UserRole.bhw, isWeb: true),
          (role: UserRole.nurse, isWeb: true),
          (role: UserRole.admin, isWeb: true),
        ]) {
          SharedPreferences.setMockInitialValues({});
          final account = MockData.users.firstWhere(
            (user) => user.role == entry.role,
          );
          final user = await AuthService(isWebPlatform: entry.isWeb).login(
            emailOrUsername: account.email ?? account.username!,
            password: MockData.demoPassword,
          );
          expect(user.role, entry.role);
        }
      },
    );

    test(
      'restored wrong-platform session is rejected and removed',
      skip: !AppConfig.useMockData
          ? 'Requires test fixtures (ENABLE_TEST_FIXTURES=true)'
          : false,
      () async {
        final staff = MockData.users.firstWhere(
          (user) => user.role == UserRole.bhw,
        );
        SharedPreferences.setMockInitialValues({
          AppConstants.currentUserKey: jsonEncode(staff.toJson()),
        });

        await expectLater(
          AuthService(isWebPlatform: false).getCurrentUser(),
          throwsA(isA<PlatformRoleAccessException>()),
        );
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString(AppConstants.currentUserKey), isNull);
      },
    );

    testWidgets(
      'wrong-platform sign-in explains where the account can be used',
      skip: !AppConfig.useMockData,
      (tester) async {
        final parent = MockData.users.firstWhere(
          (user) => user.role == UserRole.parent,
        );
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authServiceProvider.overrideWithValue(
                AuthService(isWebPlatform: true),
              ),
            ],
            child: const MaterialApp(home: LoginScreen()),
          ),
        );
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextFormField).at(0), parent.email!);
        await tester.enterText(
          find.byType(TextFormField).at(1),
          MockData.demoPassword,
        );
        await tester.tap(find.text('Sign In'));
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Parent accounts can only sign in'),
          findsOneWidget,
        );
        expect(find.textContaining('Open the Android app'), findsOneWidget);
      },
    );
  });
}
