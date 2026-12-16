import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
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

class _MissingProfileAuthService extends AuthService {
  _MissingProfileAuthService({this.missingAtStartup = false});

  final bool missingAtStartup;
  String? recoveredFullName;
  String? recoveredContactNumber;

  @override
  Future<AppUser?> getCurrentUser() async {
    if (missingAtStartup) throw const MissingAccountProfileException();
    return null;
  }

  @override
  Future<AppUser> login({
    required String emailOrUsername,
    required String password,
  }) async {
    throw const MissingAccountProfileException();
  }

  @override
  Future<AppUser> recoverMissingProfile({
    required String fullName,
    required String contactNumber,
    required UserRole role,
    required String barangayId,
    required String purokId,
  }) async {
    recoveredFullName = fullName;
    recoveredContactNumber = contactNumber;
    return AppUser(
      id: 'recovered-user',
      fullName: fullName,
      contactNumber: contactNumber,
      role: role,
      barangayId: barangayId,
      purokId: purokId,
      status: AccountStatus.active,
      createdAt: DateTime(2026, 12, 1),
    );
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

  test('builds a self-recovery profile with a restricted role and status', () {
    expect(
      AuthService.profileRecoveryPayload(
        authUserId: 'authenticated-user-id',
        authEmail: 'verified@email.com',
        fullName: 'Jamie Parent',
        contactNumber: '09171234567',
        role: UserRole.parent,
        barangayId: 'barangay-1',
        purokId: 'purok-1',
      ),
      {
        'id': 'authenticated-user-id',
        'full_name': 'Jamie Parent',
        'email': 'verified@email.com',
        'username': null,
        'contact_number': '09171234567',
        'role': 'parent',
        'status': 'active',
        'barangay_id': 'barangay-1',
        'purok_id': 'purok-1',
      },
    );
    expect(
      AuthService.profileRecoveryPayload(
        authUserId: 'authenticated-user-id',
        authEmail: 'worker@paketcare.local',
        fullName: 'Jamie Worker',
        contactNumber: '09171234567',
        role: UserRole.bhw,
        barangayId: 'barangay-1',
        purokId: 'purok-1',
      )['status'],
      'pending',
    );
    expect(
      () => AuthService.profileRecoveryPayload(
        authUserId: 'authenticated-user-id',
        authEmail: 'admin@example.com',
        fullName: 'Admin',
        contactNumber: '09171234567',
        role: UserRole.admin,
        barangayId: 'barangay-1',
        purokId: 'purok-1',
      ),
      throwsArgumentError,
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
    'login offers profile recovery after valid auth without a profile',
    (tester) async {
      final authService = _MissingProfileAuthService();
      final router = GoRouter(
        routes: [
          GoRoute(path: '/', builder: (_, _) => const LoginScreen()),
          GoRoute(
            path: '/parent',
            builder: (_, _) => const Text('Parent home'),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [authServiceProvider.overrideWithValue(authService)],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextFormField).at(0),
        'parent@email.com',
      );
      await tester.enterText(find.byType(TextFormField).at(1), 'password123');
      await tester.tap(find.text('Sign In'));
      await tester.pumpAndSettle();

      expect(find.text('Complete profile'), findsOneWidget);
      await tester.tap(find.text('Complete profile'));
      await tester.pumpAndSettle();

      expect(find.text('Complete your account profile'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('profile_recovery_full_name')),
        'Jamie Parent',
      );
      await tester.enterText(
        find.byKey(const ValueKey('profile_recovery_contact_number')),
        '09171234567',
      );
      await tester.tap(find.text('Save profile'));
      await tester.pumpAndSettle();

      expect(find.text('Parent home'), findsOneWidget);
      expect(authService.recoveredFullName, 'Jamie Parent');
      expect(authService.recoveredContactNumber, '09171234567');
    },
  );

  testWidgets('login offers recovery when a saved session has no profile', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authServiceProvider.overrideWithValue(
            _MissingProfileAuthService(missingAtStartup: true),
          ),
        ],
        child: const MaterialApp(home: LoginScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Complete profile'), findsOneWidget);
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
