import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paket_care/screens/auth/auth_screens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pumpRegistration(
  WidgetTester tester, {
  required bool isWebPlatform,
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(390, 844);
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
}
