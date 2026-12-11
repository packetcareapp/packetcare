import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paket_care/models/models.dart';
import 'package:paket_care/providers/providers.dart';
import 'package:paket_care/router/app_router.dart';
import 'package:paket_care/screens/auth/auth_screens.dart';
import 'package:paket_care/services/auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _SignedOutAuthNotifier extends StateNotifier<AsyncValue<AppUser?>>
    implements AuthNotifier {
  _SignedOutAuthNotifier() : super(const AsyncValue.data(null));

  @override
  Future<void> logout() async {
    state = const AsyncValue.data(null);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RecordingAuthService extends AuthService {
  _RecordingAuthService({this.resetError, bool isWebPlatform = true})
    : super(isWebPlatform: isWebPlatform);

  final Object? resetError;
  String? requestedEmail;
  String? updatedPassword;

  @override
  Future<void> resetPassword(String email) async {
    requestedEmail = email;
    if (resetError != null) throw resetError!;
  }

  @override
  Future<void> updatePassword({required String newPassword}) async {
    updatedPassword = newPassword;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('password recovery asks for an email link, not an SMS code', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authServiceProvider.overrideWithValue(_RecordingAuthService()),
        ],
        child: const MaterialApp(home: ForgotPasswordScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Email address'), findsOneWidget);
    expect(find.text('Send Recovery Link'), findsOneWidget);
    expect(find.textContaining('recovery code'), findsNothing);
    expect(find.textContaining('Mobile Number'), findsNothing);
    expect(find.textContaining('SMS'), findsNothing);
  });

  testWidgets(
    'password recovery sends the trimmed email and confirms success',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final authService = _RecordingAuthService();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [authServiceProvider.overrideWithValue(authService)],
          child: const MaterialApp(home: ForgotPasswordScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField), ' user@example.com ');
      await tester.tap(find.text('Send Recovery Link'));
      await tester.pumpAndSettle();

      expect(authService.requestedEmail, 'user@example.com');
      expect(find.textContaining('Check your email'), findsOneWidget);
    },
  );

  testWidgets(
    'mobile password recovery opens the web flow without sending from native',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final authService = _RecordingAuthService(isWebPlatform: false);
      String? launchedUrl;
      const launcherChannel = MethodChannel('plugins.flutter.io/url_launcher');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        launcherChannel,
        (call) async {
          launchedUrl = call.arguments['url'] as String?;
          return true;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          launcherChannel,
          null,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [authServiceProvider.overrideWithValue(authService)],
          child: const MaterialApp(home: ForgotPasswordScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Continue in Browser'), findsOneWidget);
      expect(find.text('Email address'), findsNothing);
      await tester.tap(find.text('Continue in Browser'));
      await tester.pumpAndSettle();

      expect(
        launchedUrl,
        'https://packetcare-health-system.vercel.app/forgot-password',
      );
      expect(authService.requestedEmail, isNull);
    },
  );

  testWidgets('password recovery displays the send failure and can retry', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final authService = _RecordingAuthService(
      resetError: Exception('Email service unavailable'),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [authServiceProvider.overrideWithValue(authService)],
        child: const MaterialApp(home: ForgotPasswordScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField), 'user@example.com');
    await tester.tap(find.text('Send Recovery Link'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Email service unavailable'), findsOneWidget);
    expect(find.text('Send Recovery Link'), findsOneWidget);
  });

  testWidgets('logged-out recovery link opens reset screen before onboarding', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer(
      overrides: [
        authStateProvider.overrideWith((ref) => _SignedOutAuthNotifier()),
        authServiceProvider.overrideWithValue(_RecordingAuthService()),
      ],
    );
    addTearDown(container.dispose);
    final router = container.read(routerProvider);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    router.go('/reset-password');
    await tester.pumpAndSettle();

    expect(find.text('Set a new password'), findsOneWidget);
  });

  testWidgets('reset screen saves a new password after confirmation', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final authService = _RecordingAuthService();
    final container = ProviderContainer(
      overrides: [
        authStateProvider.overrideWith((ref) => _SignedOutAuthNotifier()),
        authServiceProvider.overrideWithValue(authService),
      ],
    );
    addTearDown(container.dispose);
    final router = container.read(routerProvider);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    router.go('/reset-password');
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).at(0), 'NewPass123!');
    await tester.enterText(find.byType(TextFormField).at(1), 'NewPass123!');
    await tester.tap(find.text('Save New Password'));
    await tester.pumpAndSettle();

    expect(authService.updatedPassword, 'NewPass123!');
    expect(find.textContaining('Password updated'), findsOneWidget);
  });

  testWidgets('reset screen rejects mismatched password confirmation', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final authService = _RecordingAuthService();
    final container = ProviderContainer(
      overrides: [
        authStateProvider.overrideWith((ref) => _SignedOutAuthNotifier()),
        authServiceProvider.overrideWithValue(authService),
      ],
    );
    addTearDown(container.dispose);
    final router = container.read(routerProvider);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    router.go('/reset-password');
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).at(0), 'NewPass123!');
    await tester.enterText(find.byType(TextFormField).at(1), 'Different123!');
    await tester.tap(find.text('Save New Password'));
    await tester.pumpAndSettle();

    expect(authService.updatedPassword, isNull);
    expect(find.textContaining('Passwords do not match'), findsOneWidget);
  });
}
