import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:paket_care/config/app_theme.dart';
import 'package:paket_care/config/constants.dart';
import 'package:paket_care/data/locations/location_data.dart';
import 'package:paket_care/models/models.dart';
import 'package:paket_care/providers/providers.dart';
import 'package:paket_care/screens/bhw/bhw_screens.dart';
import 'package:paket_care/services/auth_service.dart';

class _MockAuthNotifier extends StateNotifier<AsyncValue<AppUser?>> implements AuthNotifier {
  _MockAuthNotifier(super.state);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('BHW Dashboard Action Buttons and Theme Rendering Tests', () {
    testWidgets('BhwDashboardScreen renders triage cards and buttons in dark mode without crashing', (tester) async {
      final bhwUser = AppUser(
        id: 'bhw-puyat-dark-test',
        fullName: 'Ana Reyes',
        email: 'ana.bhw@email.com',
        role: UserRole.bhw,
        municipalityId: 'mun-carmen',
        barangayId: LocationData.defaultBarangayId,
        barangayName: 'Barangay Puyat',
        createdAt: DateTime.now(),
      );

      final container = ProviderContainer(
        overrides: [
          authStateProvider.overrideWith(
            (ref) => _MockAuthNotifier(AsyncValue.data(bhwUser)),
          ),
        ],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const Scaffold(
              body: BhwDashboardScreen(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Check header and cards render properly in dark mode
      expect(find.text('Hello, Ana'), findsOneWidget);
      expect(find.textContaining('Barangay Puyat'), findsWidgets);
      expect(find.text('Needs attention today'), findsOneWidget);
      expect(find.text('Sofia Santos'), findsOneWidget);
      expect(find.text('Call'), findsWidgets);
      expect(find.text('Profile'), findsWidgets);
      expect(find.text('Record'), findsWidgets);
    });

    testWidgets('BhwDashboardScreen renders triage cards and buttons in light mode without crashing', (tester) async {
      final bhwUser = AppUser(
        id: 'bhw-puyat-light-test',
        fullName: 'Ana Reyes',
        email: 'ana.bhw@email.com',
        role: UserRole.bhw,
        municipalityId: 'mun-carmen',
        barangayId: LocationData.defaultBarangayId,
        barangayName: 'Barangay Puyat',
        createdAt: DateTime.now(),
      );

      final container = ProviderContainer(
        overrides: [
          authStateProvider.overrideWith(
            (ref) => _MockAuthNotifier(AsyncValue.data(bhwUser)),
          ),
        ],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const Scaffold(
              body: BhwDashboardScreen(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Check header and cards render properly in light mode
      expect(find.text('Hello, Ana'), findsOneWidget);
      expect(find.textContaining('Barangay Puyat'), findsWidgets);
      expect(find.text('Sofia Santos'), findsOneWidget);
      expect(find.text('Call'), findsWidgets);
      expect(find.text('Profile'), findsWidgets);
      expect(find.text('Record'), findsWidgets);
    });
  });
}
