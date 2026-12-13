import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paket_care/screens/auth/auth_screens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pumpRegistration(
  WidgetTester tester, {
  required bool isWebPlatform,
  Size screenSize = const Size(390, 844),
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = screenSize;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(home: RegisterScreen(isWebPlatform: isWebPlatform)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Android registration offers only parent accounts', (
    tester,
  ) async {
    await _pumpRegistration(tester, isWebPlatform: false);

    expect(find.text('Parent / Caregiver'), findsOneWidget);
    expect(find.text('Barangay Health Worker (BHW)'), findsNothing);
    expect(find.text('Nurse'), findsNothing);
    expect(find.text('Admin'), findsNothing);
  });

  testWidgets('web registration offers BHW and nurse but not parent/admin', (
    tester,
  ) async {
    await _pumpRegistration(tester, isWebPlatform: true);

    expect(find.text('Parent / Caregiver'), findsNothing);
    expect(find.text('Barangay Health Worker (BHW)'), findsOneWidget);
    expect(find.text('Nurse'), findsOneWidget);
    expect(find.text('Admin'), findsNothing);
  });

  testWidgets('registration review fits on a narrow phone screen', (
    tester,
  ) async {
    await _pumpRegistration(
      tester,
      isWebPlatform: false,
      screenSize: const Size(360, 800),
    );

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Maria');
    await tester.enterText(find.byType(TextFormField).at(2), 'Santos');
    await tester.enterText(find.byType(TextFormField).at(4), '09171234567');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'maria@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'Care1234');
    await tester.enterText(find.byType(TextFormField).at(2), 'Care1234');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Registration Summary'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
