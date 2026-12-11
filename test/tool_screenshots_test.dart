// Screenshot tool: renders key screens to PNG with real fonts (for review
// and manuscript screenshots). Skipped unless SHOT_DIR is given:
//   flutter test test/tool_screenshots_test.dart --dart-define=SHOT_DIR=<dir>
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paket_care/config/app_theme.dart';
import 'package:paket_care/config/constants.dart';
import 'package:paket_care/data/mock/mock_data.dart';
import 'package:paket_care/models/models.dart';
import 'package:paket_care/providers/providers.dart';
import 'package:paket_care/router/app_router.dart';
import 'package:paket_care/screens/auth/auth_screens.dart';
import 'package:paket_care/screens/bhw/bhw_screens.dart';
import 'package:paket_care/screens/nurse/nurse_screens.dart';
import 'package:paket_care/screens/parent/parent_screens.dart';
import 'package:shared_preferences/shared_preferences.dart';

String get _fonts =>
    '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
const _dir = String.fromEnvironment('SHOT_DIR');

class _MockAuth extends StateNotifier<AsyncValue<AppUser?>>
    implements AuthNotifier {
  _MockAuth(super.state);
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

Future<void> _loadFonts() async {
  Future<ByteData> f(String n) async =>
      ByteData.view(File('$_fonts/$n').readAsBytesSync().buffer);
  final roboto = FontLoader('Roboto')
    ..addFont(f('roboto-regular.ttf'))
    ..addFont(f('roboto-medium.ttf'))
    ..addFont(f('roboto-bold.ttf'));
  await roboto.load();
  // Text with no explicit family (e.g. button labels) uses the test default
  // font; point it at Roboto too so screenshots match a real device.
  final fallback = FontLoader('FlutterTest')
    ..addFont(f('roboto-regular.ttf'))
    ..addFont(f('roboto-medium.ttf'))
    ..addFont(f('roboto-bold.ttf'));
  await fallback.load();
  final icons = FontLoader('MaterialIcons')
    ..addFont(f('materialicons-regular.otf'));
  await icons.load();
}

/// Gives every text role Roboto (buttons, inputs, app bar…) like a device.
ThemeData _withRoboto(ThemeData t) {
  TextStyle? r(TextStyle? x) => x?.copyWith(fontFamily: 'Roboto');
  WidgetStateProperty<TextStyle?>? rs(WidgetStateProperty<TextStyle?>? p) =>
      p == null ? null : WidgetStatePropertyAll(r(p.resolve({})));
  return t.copyWith(
    textTheme: t.textTheme.apply(fontFamily: 'Roboto'),
    primaryTextTheme: t.primaryTextTheme.apply(fontFamily: 'Roboto'),
    appBarTheme: t.appBarTheme.copyWith(
      titleTextStyle: r(t.appBarTheme.titleTextStyle),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: t.filledButtonTheme.style?.copyWith(
        textStyle: rs(t.filledButtonTheme.style?.textStyle),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: t.elevatedButtonTheme.style?.copyWith(
        textStyle: rs(t.elevatedButtonTheme.style?.textStyle),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: t.outlinedButtonTheme.style?.copyWith(
        textStyle: rs(t.outlinedButtonTheme.style?.textStyle),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: t.textButtonTheme.style?.copyWith(
        textStyle: rs(t.textButtonTheme.style?.textStyle),
      ),
    ),
    inputDecorationTheme: t.inputDecorationTheme.copyWith(
      hintStyle: r(t.inputDecorationTheme.hintStyle),
      labelStyle: r(t.inputDecorationTheme.labelStyle),
      errorStyle: r(t.inputDecorationTheme.errorStyle),
      helperStyle: r(t.inputDecorationTheme.helperStyle),
    ),
    chipTheme: t.chipTheme.copyWith(labelStyle: r(t.chipTheme.labelStyle)),
    snackBarTheme: t.snackBarTheme.copyWith(
      contentTextStyle: r(t.snackBarTheme.contentTextStyle),
    ),
    tabBarTheme: t.tabBarTheme.copyWith(
      labelStyle: r(t.tabBarTheme.labelStyle),
      unselectedLabelStyle: r(t.tabBarTheme.unselectedLabelStyle),
    ),
  );
}

Future<void> _shot(
  WidgetTester tester,
  String name,
  Widget screen, {
  UserRole? role,
  bool dark = false,
  bool inScaffold = true,
  Size size = const Size(390, 844),
  String? location, // render the full app (router + shell) at this route
}) async {
  SharedPreferences.setMockInitialValues({
    AppConstants.onboardingCompleteKey: true,
  });
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  final container = ProviderContainer(
    overrides: [
      authStateProvider.overrideWith(
        (ref) => _MockAuth(
          AsyncValue.data(
            role == null
                ? null
                : MockData.users.firstWhere((u) => u.role == role),
          ),
        ),
      ),
    ],
  );
  final key = GlobalKey();
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: UncontrolledProviderScope(
        container: container,
        child: location != null
            ? MaterialApp.router(
                debugShowCheckedModeBanner: false,
                theme: _withRoboto(AppTheme.light),
                darkTheme: _withRoboto(AppTheme.dark),
                themeMode: dark ? ThemeMode.dark : ThemeMode.light,
                routerConfig: container.read(routerProvider),
              )
            : MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: _withRoboto(AppTheme.light),
                darkTheme: _withRoboto(AppTheme.dark),
                themeMode: dark ? ThemeMode.dark : ThemeMode.light,
                home: inScaffold ? Scaffold(body: screen) : screen,
              ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  if (location != null) {
    container.read(routerProvider).go(location);
    await tester.pumpAndSettle();
  }
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_dir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
  container.dispose();
}

void main() {
  setUpAll(() async {
    if (_dir.isNotEmpty) await _loadFonts();
  });

  testWidgets('screens', (tester) async {
    if (_dir.isEmpty) return;
    await _shot(tester, 'login_light', const LoginScreen(), inScaffold: false);
    await _shot(
      tester,
      'login_compact',
      const LoginScreen(),
      inScaffold: false,
      size: const Size(390, 600),
    );
    await _shot(
      tester,
      'login_dark',
      const LoginScreen(),
      inScaffold: false,
      dark: true,
    );
    await _shot(
      tester,
      'parent_home',
      const ParentDashboardScreen(),
      role: UserRole.parent,
    );
    await _shot(
      tester,
      'parent_child',
      const ChildDetailsScreen(childId: 'child-1'),
      role: UserRole.parent,
      inScaffold: false,
    );
    await _shot(
      tester,
      'bhw_home',
      const BhwDashboardScreen(),
      role: UserRole.bhw,
    );
    await _shot(
      tester,
      'bhw_register',
      const RegisterChildScreen(),
      role: UserRole.bhw,
      inScaffold: false,
    );
    await _shot(
      tester,
      'nurse_record',
      const NurseChildRecordScreen(childId: 'child-1'),
      role: UserRole.nurse,
      inScaffold: false,
    );
    await _shot(
      tester,
      'nurse_record_dark',
      const NurseChildRecordScreen(childId: 'child-1'),
      role: UserRole.nurse,
      inScaffold: false,
      dark: true,
    );
    await _shot(
      tester,
      'bhw_profile',
      const BhwProfileScreen(),
      role: UserRole.bhw,
    );

    // Desktop web layout (full app with sidebar).
    const desktop = Size(1440, 900);
    for (final (name, role, route) in [
      ('desktop_bhw_home', UserRole.bhw, '/bhw'),
      ('desktop_bhw_children', UserRole.bhw, '/bhw/children'),
      ('desktop_bhw_register', UserRole.bhw, '/bhw/register-child'),
      ('desktop_nurse_children', UserRole.nurse, '/nurse/children'),
      ('desktop_nurse_record', UserRole.nurse, '/nurse/child/child-1'),
    ]) {
      await _shot(
        tester,
        name,
        const SizedBox(),
        role: role,
        size: desktop,
        location: route,
      );
    }
  });
}
