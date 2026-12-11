import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paket_care/models/models.dart';
import 'package:paket_care/providers/providers.dart';
import 'package:paket_care/router/app_router.dart';
import 'package:paket_care/screens/auth/auth_screens.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _SignedOutAuthNotifier extends StateNotifier<AsyncValue<AppUser?>>
    implements AuthNotifier {
  _SignedOutAuthNotifier() : super(const AsyncValue.data(null));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('password recovery asks for an email link, not an SMS code', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: ForgotPasswordScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Email address'), findsOneWidget);
    expect(find.text('Send Recovery Link'), findsOneWidget);
    expect(find.textContaining('recovery code'), findsNothing);
    expect(find.textContaining('Mobile Number'), findsNothing);
  });

  testWidgets('logged-out deep link can open the password reset route', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'onboarding_complete': true,
    });
    final container = ProviderContainer(
      overrides: [
        authStateProvider.overrideWith((ref) => _SignedOutAuthNotifier()),
      ],
    );
    addTearDown(container.dispose);
    final router = container.read(routerProvider);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    router.go('/reset-password');
    await tester.pumpAndSettle();

    expect(find.text('Set a new password'), findsOneWidget);
  });
}
