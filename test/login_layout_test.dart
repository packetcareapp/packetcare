import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paket_care/screens/auth/auth_screens.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('short phone login keeps the sign-in action in view', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: LoginScreen())),
    );
    await tester.pumpAndSettle();

    final signInButton = tester.getRect(
      find.ancestor(
        of: find.text('Sign In'),
        matching: find.byType(ElevatedButton),
      ),
    );
    expect(signInButton.top, greaterThanOrEqualTo(0));
    expect(signInButton.bottom, lessThanOrEqualTo(600));
    expect(tester.takeException(), isNull);
  });
}
