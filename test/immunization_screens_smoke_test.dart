import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paket_care/config/constants.dart';
import 'package:paket_care/data/mock/mock_data.dart';
import 'package:paket_care/models/models.dart';
import 'package:paket_care/providers/providers.dart';
import 'package:paket_care/screens/bhw/bhw_screens.dart';
import 'package:paket_care/screens/nurse/nurse_screens.dart';
import 'package:paket_care/screens/parent/parent_screens.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockAuthNotifier extends StateNotifier<AsyncValue<AppUser?>>
    implements AuthNotifier {
  _MockAuthNotifier(super.state);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

AppUser _user(UserRole role) =>
    MockData.users.firstWhere((u) => u.role == role);

/// Renders a screen as [role], at phone width (360px) unless [width] is set.
Future<void> _pump(
  WidgetTester tester,
  UserRole role,
  Widget screen, {
  double width = 360,
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = Size(width, 780);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final container = ProviderContainer(
    overrides: [
      authStateProvider.overrideWith(
        (ref) => _MockAuthNotifier(AsyncValue.data(_user(role))),
      ),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(home: Scaffold(body: screen)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Nurse: child immunization record renders with actions', (
    tester,
  ) async {
    await _pump(
      tester,
      UserRole.nurse,
      const NurseChildRecordScreen(childId: 'child-1'),
    );
    expect(find.text('Sofia Santos'), findsOneWidget);
    expect(find.text('Record vaccination'), findsOneWidget);
    expect(find.text('BCG Vaccine'), findsOneWidget);

    // Tap a pending dose slot: the nurse gets record / return-date options.
    await tester.scrollUntilVisible(
      find.text('Inactivated Polio Vaccine (IPV)'),
      200,
    );
    final slot = find.textContaining('Due ').last;
    await tester.ensureVisible(slot);
    await tester.pumpAndSettle();
    await tester.tap(slot);
    await tester.pumpAndSettle();
    expect(find.text('Record this dose'), findsOneWidget);
    expect(find.text('Set return date'), findsOneWidget);
  });

  testWidgets('Nurse: dashboard renders', (tester) async {
    await _pump(tester, UserRole.nurse, const NurseDashboardScreen());
    expect(find.text('Vaccination desk'), findsOneWidget);
    expect(find.text('Record a vaccination'), findsOneWidget);
  });

  testWidgets('BHW: read-only record with registration details', (
    tester,
  ) async {
    await _pump(
      tester,
      UserRole.bhw,
      const BhwChildDetailsScreen(childId: 'child-1'),
    );
    expect(find.text("Mother's name"), findsOneWidget);
    expect(find.text('PUY-0001'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('recorded by the health center nurse'),
      200,
    );
    expect(find.text('Record vaccination'), findsNothing);
    expect(find.byIcon(Icons.delete_outline), findsNothing);
  });

  testWidgets('BHW: registration form shows the card fields', (tester) async {
    // Tablet width: the existing phone-number field overflows at 360px under
    // the test font's square glyphs (it renders fine with real fonts).
    await _pump(tester, UserRole.bhw, const RegisterChildScreen(), width: 600);
    for (final label in [
      'Address',
      "Mother's name",
      "Father's name",
      'Birth height (cm)',
      'Birth weight (kg)',
      'Health center',
      'Family no.',
    ]) {
      final finder = find.text(label);
      await tester.scrollUntilVisible(
        finder,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(finder, findsOneWidget, reason: label);
    }
  });

  testWidgets('Parent: child details show the visit grid, no edit button', (
    tester,
  ) async {
    await _pump(
      tester,
      UserRole.parent,
      const ChildDetailsScreen(childId: 'child-1'),
    );
    expect(find.byIcon(Icons.edit_outlined), findsNothing);
    await tester.scrollUntilVisible(find.text('Bakuna'), 300);
    expect(find.text('5th Visit'), findsOneWidget);
  });
}
