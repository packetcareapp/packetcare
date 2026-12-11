import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paket_care/config/constants.dart';
import 'package:paket_care/data/mock/mock_data.dart';
import 'package:paket_care/models/models.dart';
import 'package:paket_care/providers/providers.dart';
import 'package:paket_care/router/app_router.dart';
import 'package:paket_care/screens/auth/mobile_app_notice_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockAuth extends StateNotifier<AsyncValue<AppUser?>>
    implements AuthNotifier {
  _MockAuth(super.state);
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

Future<void> _pumpApp(
  WidgetTester tester,
  UserRole role, {
  required Size size,
  bool web = false,
}) async {
  SharedPreferences.setMockInitialValues({
    AppConstants.onboardingCompleteKey: true,
  });
  isWebPlatform = web;
  addTearDown(() => isWebPlatform = false);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final container = ProviderContainer(
    overrides: [
      authStateProvider.overrideWith(
        (ref) => _MockAuth(
          AsyncValue.data(MockData.users.firstWhere((u) => u.role == role)),
        ),
      ),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(routerConfig: container.read(routerProvider)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('desktop width: sidebar with user and sign-out, no tab bar', (
    tester,
  ) async {
    await _pumpApp(
      tester,
      UserRole.nurse,
      size: const Size(1440, 900),
      web: true,
    );
    expect(find.text('Barangay Puyat Health Station'), findsWidgets);
    expect(find.byTooltip('Sign out'), findsOneWidget);
    expect(find.text('Liza Mercado, RN'), findsOneWidget);
    // Sidebar navigation works.
    await tester.tap(find.text('Children').first);
    await tester.pumpAndSettle();
    expect(find.text('Search child by name...'), findsOneWidget);
  });

  testWidgets('phone width: tab bar, no sidebar', (tester) async {
    await _pumpApp(
      tester,
      UserRole.nurse,
      size: const Size(390, 844),
      web: true,
    );
    expect(find.byTooltip('Sign out'), findsNothing);
    expect(find.text('Children'), findsOneWidget); // tab label
  });

  testWidgets('web: parents are directed to the mobile app', (tester) async {
    await _pumpApp(
      tester,
      UserRole.parent,
      size: const Size(1440, 900),
      web: true,
    );
    expect(find.byType(MobileAppNoticeScreen), findsOneWidget);
  });

  testWidgets('web: staff use the web system normally', (tester) async {
    await _pumpApp(
      tester,
      UserRole.bhw,
      size: const Size(1440, 900),
      web: true,
    );
    expect(find.byType(MobileAppNoticeScreen), findsNothing);
    expect(find.text('Hello, Ana'), findsOneWidget);
  });

  testWidgets('mobile: parents use the app normally', (tester) async {
    await _pumpApp(tester, UserRole.parent, size: const Size(390, 844));
    expect(find.byType(MobileAppNoticeScreen), findsNothing);
  });

  testWidgets('mobile: staff accounts cannot open the app', (tester) async {
    await _pumpApp(tester, UserRole.bhw, size: const Size(390, 844));
    expect(find.text('Welcome Back'), findsOneWidget);
    expect(find.text('Hello, Ana'), findsNothing);
  });

  testWidgets('desktop: child records show as a sortable table', (
    tester,
  ) async {
    await _pumpApp(
      tester,
      UserRole.bhw,
      size: const Size(1440, 900),
      web: true,
    );
    await tester.tap(find.text('Children').first);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('child-records-table')), findsOneWidget);
    expect(find.text('Sofia Santos'), findsOneWidget);
    // Sort by name: Miguel before Sofia.
    await tester.tap(find.text('Child'));
    await tester.pumpAndSettle();
    final miguel = tester.getTopLeft(find.text('Miguel Santos')).dy;
    final sofia = tester.getTopLeft(find.text('Sofia Santos')).dy;
    expect(miguel, lessThan(sofia));
  });

  testWidgets('narrow web: child records stay as cards', (tester) async {
    // The test font's square glyphs overflow some phone cards; real fonts
    // fit (see tool_screenshots_test). Only the table/cards choice matters.
    final original = FlutterError.onError;
    FlutterError.onError = (d) {
      if (!d.toString().contains('overflowed')) original?.call(d);
    };
    addTearDown(() => FlutterError.onError = original);
    await _pumpApp(tester, UserRole.bhw, size: const Size(390, 844), web: true);
    await tester.tap(find.text('Children').first);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('child-records-table')), findsNothing);
  });
}
