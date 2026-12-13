import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paket_care/config/constants.dart';
import 'package:paket_care/data/locations/location_data.dart';
import 'package:paket_care/models/models.dart';
import 'package:paket_care/providers/providers.dart';
import 'package:paket_care/screens/admin/admin_screens.dart';
import 'package:paket_care/screens/auth/auth_screens.dart';
import 'package:paket_care/screens/bhw/bhw_screens.dart';
import 'package:paket_care/screens/parent/parent_screens.dart';
import 'package:paket_care/services/auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAuthNotifier extends StateNotifier<AsyncValue<AppUser?>>
    implements AuthNotifier {
  _FakeAuthNotifier(super.state);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FailingAuthService extends AuthService {
  @override
  Future<AppUser?> getCurrentUser() async {
    throw StateError('Supabase profile lookup failed');
  }
}

class _EmailConfirmationAuthService extends AuthService {
  @override
  Future<AppUser?> getCurrentUser() async => null;

  @override
  Future<AppUser> register({
    required String fullName,
    required String contactNumber,
    required String emailOrUsername,
    required String password,
    required UserRole role,
    required String barangayId,
    required String purokId,
    bool createdByAdmin = false,
  }) async {
    throw const EmailConfirmationRequiredException();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('recognizes Supabase profile row-level security failures', () {
    expect(
      AuthService.isProfileAccessDenied(
        'PostgrestException(message: new row violates row-level security '
        'policy for table "users", code: 42501)',
      ),
      isTrue,
    );
  });

  test('recognizes a missing profile after successful authentication', () {
    expect(
      AuthService.isMissingAccountProfile(
        'PostgrestException(message: JSON object requested, '
        'no rows returned, code: PGRST116)',
      ),
      isTrue,
    );
    expect(AuthService.isMissingAccountProfile('code: 42501'), isFalse);
  });

  test('builds signup metadata without trusting its email identity', () {
    expect(
      AuthService.signupMetadata(
        fullName: 'Jamie Parent',
        contactNumber: '09171234567',
        emailOrUsername: 'jamie@example.com',
        role: UserRole.parent,
        barangayId: 'barangay-1',
        purokId: 'purok-1',
      ),
      {
        'packetcare_self_registration': true,
        'full_name': 'Jamie Parent',
        'contact_number': '09171234567',
        'username': null,
        'role': 'parent',
        'barangay_id': 'barangay-1',
        'purok_id': 'purok-1',
      },
    );
  });

  test(
    'email-confirmation signup leaves the auth provider signed out',
    () async {
      final container = ProviderContainer(
        overrides: [
          authServiceProvider.overrideWithValue(
            _EmailConfirmationAuthService(),
          ),
        ],
      );
      addTearDown(container.dispose);

      await expectLater(
        container
            .read(authStateProvider.notifier)
            .register(
              fullName: 'Jamie Parent',
              contactNumber: '09171234567',
              emailOrUsername: 'jamie@example.com',
              password: 'Password123!',
              role: UserRole.parent,
              barangayId: 'barangay-1',
              purokId: 'purok-1',
            ),
        throwsA(isA<EmailConfirmationRequiredException>()),
      );

      expect(container.read(authStateProvider).value, isNull);
      expect(container.read(authStateProvider).hasError, isFalse);
    },
  );

  test(
    'auth initialization preserves backend errors instead of signing out',
    () async {
      final container = ProviderContainer(
        overrides: [
          authServiceProvider.overrideWithValue(_FailingAuthService()),
        ],
      );
      addTearDown(container.dispose);
      container.listen(authStateProvider, (_, _) {}, fireImmediately: true);

      await Future<void>.delayed(Duration.zero);

      expect(container.read(authStateProvider).hasError, isTrue);
      expect(
        container.read(authStateProvider).error.toString(),
        contains('Supabase profile lookup failed'),
      );
    },
  );

  testWidgets('login displays an auth initialization failure', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith(
            (ref) => _FakeAuthNotifier(
              AsyncValue.error(
                StateError('Supabase profile lookup failed'),
                StackTrace.current,
              ),
            ),
          ),
        ],
        child: const MaterialApp(home: LoginScreen()),
      ),
    );

    expect(
      find.textContaining('Supabase profile lookup failed'),
      findsOneWidget,
    );
  });

  testWidgets(
    'admin dashboard displays backend errors for dashboard sections',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            coverageStatsProvider.overrideWith(
              (ref) async => const CoverageStats(
                totalChildren: 0,
                completed: 0,
                due: 0,
                overdue: 0,
                upcoming: 0,
                coveragePercent: 0,
              ),
            ),
            usersProvider.overrideWith((ref, role) async => <AppUser>[]),
            defaultersProvider.overrideWith(
              (ref, barangayId) async =>
                  throw StateError('Defaulters query unavailable'),
            ),
            municipalCoverageProvider.overrideWith(
              (ref) async => throw StateError('Coverage query unavailable'),
            ),
            announcementsProvider.overrideWith(
              (ref, publishedOnly) async =>
                  throw StateError('Announcements query unavailable'),
            ),
            serviceRequestsProvider.overrideWith(
              (ref, filter) async =>
                  throw StateError('Requests query unavailable'),
            ),
          ],
          child: const MaterialApp(home: AdminDashboardScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Defaulters query unavailable'),
        findsOneWidget,
      );
      expect(find.textContaining('Coverage query unavailable'), findsOneWidget);
      expect(
        find.textContaining('Announcements query unavailable'),
        findsOneWidget,
      );
      expect(find.textContaining('Requests query unavailable'), findsOneWidget);
    },
  );

  testWidgets('coverage analytics displays roadmap query errors', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          coverageStatsProvider.overrideWith(
            (ref) async => const CoverageStats(
              totalChildren: 0,
              completed: 0,
              due: 0,
              overdue: 0,
              upcoming: 0,
              coveragePercent: 0,
            ),
          ),
          municipalCoverageProvider.overrideWith((ref) async => []),
          municipalRoadmapProvider.overrideWith(
            (ref, municipalityId) async =>
                throw StateError('Roadmap query unavailable'),
          ),
        ],
        child: const MaterialApp(home: CoverageAnalyticsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).first, const Offset(0, -2500));
    await tester.pumpAndSettle();

    expect(find.textContaining('Roadmap query unavailable'), findsOneWidget);
  });

  testWidgets('coverage analytics displays coverage query errors', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          coverageStatsProvider.overrideWith(
            (ref) async => const CoverageStats(
              totalChildren: 0,
              completed: 0,
              due: 0,
              overdue: 0,
              upcoming: 0,
              coveragePercent: 0,
            ),
          ),
          municipalCoverageProvider.overrideWith(
            (ref) async => throw StateError('Coverage analytics unavailable'),
          ),
          municipalRoadmapProvider.overrideWith((ref, id) async => []),
        ],
        child: const MaterialApp(home: CoverageAnalyticsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).first, const Offset(0, -800));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Coverage analytics unavailable'),
      findsOneWidget,
    );
  });

  testWidgets('BHW dashboard displays request and sync errors', (tester) async {
    final bhw = AppUser(
      id: 'bhw-error-test',
      fullName: 'Ana Reyes',
      role: UserRole.bhw,
      barangayId: LocationData.defaultBarangayId,
      barangayName: 'Barangay Puyat',
      createdAt: DateTime(2026, 1, 1),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith(
            (ref) => _FakeAuthNotifier(AsyncValue.data(bhw)),
          ),
          childrenProvider.overrideWith((ref, filter) async => <Child>[]),
          syncStatusProvider.overrideWith(
            (ref) async => throw StateError('Sync status unavailable'),
          ),
          serviceRequestsProvider.overrideWith(
            (ref, filter) async => throw StateError('BHW requests unavailable'),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: BhwDashboardScreen())),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Needs attention'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Sync status unavailable'), findsOneWidget);
    expect(find.textContaining('BHW requests unavailable'), findsOneWidget);
  });

  testWidgets('parent dashboard displays announcement and request errors', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final parent = AppUser(
      id: 'parent-error-test',
      fullName: 'Parent User',
      role: UserRole.parent,
      createdAt: DateTime(2026, 1, 1),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith(
            (ref) => _FakeAuthNotifier(AsyncValue.data(parent)),
          ),
          childrenProvider.overrideWith((ref, filter) async => <Child>[]),
          announcementsProvider.overrideWith(
            (ref, publishedOnly) async =>
                throw StateError('Parent announcements unavailable'),
          ),
          serviceRequestsProvider.overrideWith(
            (ref, filter) async =>
                throw StateError('Parent requests unavailable'),
          ),
        ],
        child: const MaterialApp(home: ParentDashboardScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Parent announcements unavailable'),
      findsOneWidget,
    );
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Parent requests unavailable'), findsOneWidget);
  });
}
