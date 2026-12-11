import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_theme.dart';
import '../config/constants.dart';
import '../models/models.dart';
import '../providers/providers.dart';
import '../screens/admin/admin_screens.dart';
import '../screens/auth/admin_otp_screen.dart';
import '../screens/auth/auth_screens.dart';
import '../screens/auth/mobile_app_notice_screen.dart';
import '../screens/bhw/bhw_screens.dart';
import '../screens/nurse/nurse_screens.dart';
import '../screens/onboarding/onboarding_screen.dart';
import '../screens/parent/parent_screens.dart';
import '../services/auth_service.dart';
import '../widgets/common_widgets.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

/// Whether the app runs as the web system. Overridable in tests.
bool isWebPlatform = kIsWeb;

final routerProvider = Provider<GoRouter>((ref) {
  final notifier = _RouterNotifier(ref);

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    refreshListenable: notifier,
    initialLocation: '/splash',
    redirect: (context, state) async {
      final location = state.matchedLocation;
      final authState = ref.read(authStateProvider);

      // Recovery links must survive startup, onboarding, and platform guards.
      if (location == '/reset-password') return null;

      // 1. While auth state is initializing from storage, keep on /splash
      if (authState.isLoading) {
        return location == '/splash' ? null : '/splash';
      }

      // 2. Read onboarding completion status safely
      bool onboardingComplete = false;
      try {
        onboardingComplete = await ref
            .read(authServiceProvider)
            .isOnboardingComplete()
            .timeout(const Duration(seconds: 1), onTimeout: () => false);
      } catch (_) {
        onboardingComplete = false;
      }

      // 3. If first-time user hasn't finished onboarding, route to /onboarding
      if (!onboardingComplete) {
        return location == '/onboarding' ? null : '/onboarding';
      }

      // 4. Onboarding is complete: route based on user authentication
      final user = authState.valueOrNull;

      if (user == null) {
        final isAuthAllowed =
            location == '/login' ||
            location == '/register' ||
            location == '/forgot-password';

        if (isAuthAllowed) return null;
        return '/login';
      }

      // 5. User is authenticated: redirect entry routes to role home
      final isEntryOrAuthRoute =
          location == '/splash' ||
          location == '/onboarding' ||
          location == '/login' ||
          location == '/register' ||
          location == '/forgot-password';

      // The web system is for health personnel; parents use the mobile app.
      if (isWebPlatform && user.role == UserRole.parent) {
        return location == '/mobile-app' ? null : '/mobile-app';
      }
      if (!isRoleAllowedForPlatform(user.role, isWebPlatform: isWebPlatform)) {
        return location == '/login' ? null : '/login';
      }
      if (location == '/mobile-app') return _homeForRole(user.role);

      // Administrators must confirm a one-time code before anything else.
      if (user.role == UserRole.admin && !ref.read(adminOtpVerifiedProvider)) {
        return location == '/admin/verify' ? null : '/admin/verify';
      }
      if (location == '/admin/verify') return _homeForRole(user.role);

      if (isEntryOrAuthRoute) {
        return _homeForRole(user.role);
      }

      return guardRoleRoute(user.role, location);
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const _SplashScreen()),
      GoRoute(path: '/onboarding', builder: (_, _) => const OnboardingScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(
        path: '/register',
        builder: (_, _) => RegisterScreen(isWebPlatform: isWebPlatform),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (_, _) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/reset-password',
        builder: (_, _) => const ResetPasswordScreen(),
      ),

      // Parent routes
      StatefulShellRoute.indexedStack(
        builder: (_, _, navigationShell) =>
            ParentShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/parent',
                builder: (_, _) => const ParentDashboardScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/parent/children',
                builder: (_, _) => const ParentChildListScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/parent/notifications',
                builder: (_, _) => const ParentNotificationsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/parent/profile',
                builder: (_, _) => const ParentProfileScreen(),
              ),
            ],
          ),
        ],
      ),
      // Parents are view-only: only a BHW registers children.
      GoRoute(path: '/parent/register-child', redirect: (_, _) => '/parent'),
      GoRoute(
        path: '/parent/child/:id',
        builder: (_, state) =>
            ChildDetailsScreen(childId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/parent/schedule/:id',
        redirect: (_, state) => '/parent/child/${state.pathParameters['id']}',
      ),
      GoRoute(
        path: '/parent/progress/:id',
        redirect: (_, state) => '/parent/child/${state.pathParameters['id']}',
      ),

      // BHW routes
      StatefulShellRoute.indexedStack(
        builder: (_, _, navigationShell) =>
            BhwShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/bhw',
                builder: (_, _) => const BhwDashboardScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/bhw/children',
                builder: (_, _) => const BhwChildrenListScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/bhw/defaulters',
                builder: (_, _) => const DefaulterListScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/bhw/profile',
                builder: (_, _) => const BhwProfileScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/bhw/register-child',
        builder: (_, _) => const RegisterChildScreen(),
      ),
      GoRoute(path: '/bhw/records', redirect: (_, _) => '/bhw/children'),
      GoRoute(
        path: '/bhw/search',
        builder: (_, state) => SearchChildScreen(
          isPicker: state.uri.queryParameters['picker'] == 'true',
        ),
      ),
      // Recording a vaccine is the nurse's job. Old BHW links go to the
      // read-only record.
      GoRoute(
        path: '/bhw/record-vaccination',
        redirect: (_, state) {
          final id = state.uri.queryParameters['childId'];
          return id != null ? '/bhw/child/$id' : '/bhw/children';
        },
      ),
      GoRoute(
        path: '/bhw/update/:id',
        redirect: (_, state) => '/bhw/child/${state.pathParameters['id']}',
      ),
      GoRoute(
        path: '/bhw/child/:id',
        builder: (_, state) =>
            BhwChildDetailsScreen(childId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/bhw/reports',
        builder: (_, _) => const BhwReportsScreen(),
      ),
      GoRoute(path: '/bhw/sync', builder: (_, _) => const SyncStatusScreen()),

      // Nurse routes
      StatefulShellRoute.indexedStack(
        builder: (_, _, navigationShell) =>
            NurseShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/nurse',
                builder: (_, _) => const NurseDashboardScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/nurse/children',
                builder: (_, _) => const NurseChildrenListScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/nurse/profile',
                builder: (_, _) => const NurseProfileScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/nurse/search',
        builder: (_, state) => SearchChildScreen(
          isPicker: state.uri.queryParameters['picker'] == 'true',
          routePrefix: '/nurse',
        ),
      ),
      GoRoute(
        path: '/nurse/child/:id',
        builder: (_, state) =>
            NurseChildRecordScreen(childId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/nurse/record-vaccination',
        builder: (_, state) => RecordVaccinationScreen(
          childId: state.uri.queryParameters['childId'],
          vaccineId: state.uri.queryParameters['vaccineId'],
        ),
      ),

      // Admin routes
      StatefulShellRoute.indexedStack(
        builder: (_, _, navigationShell) =>
            AdminShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/admin',
                builder: (_, _) => const AdminDashboardScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/admin/users',
                builder: (_, _) => const AdminUsersTabScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/admin/records',
                builder: (_, _) => const AdminRecordsTabScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/admin/analytics',
                builder: (_, _) => const AdminAnalyticsTabScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/admin/profile',
                builder: (_, _) => const AdminProfileScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/mobile-app',
        builder: (_, _) => const MobileAppNoticeScreen(),
      ),
      GoRoute(path: '/admin/verify', builder: (_, _) => const AdminOtpScreen()),
      GoRoute(
        path: '/admin/bhw-accounts',
        builder: (_, _) => const ManageBhwAccountsScreen(),
      ),
      GoRoute(
        path: '/admin/parent-accounts',
        builder: (_, _) => const ManageParentAccountsScreen(),
      ),
      GoRoute(
        path: '/admin/barangay-data',
        builder: (_, _) => const ManageBarangayDataScreen(),
      ),
      GoRoute(
        path: '/admin/monitor-records',
        builder: (_, _) => const MonitorRecordsScreen(),
      ),
      GoRoute(
        path: '/admin/defaulters',
        builder: (_, _) => const AdminDefaulterMonitoringScreen(),
      ),
      GoRoute(
        path: '/admin/reports',
        builder: (_, _) => const AdminReportsScreen(),
      ),
    ],
  );
});

String _homeForRole(UserRole role) {
  switch (role) {
    case UserRole.bhw:
      return '/bhw';
    case UserRole.nurse:
      return '/nurse';
    case UserRole.admin:
      return '/admin';
    case UserRole.parent:
      return '/parent';
  }
}

/// Keeps every role inside its own route tree.
String? guardRoleRoute(UserRole role, String location) {
  const roots = {
    UserRole.parent: '/parent',
    UserRole.bhw: '/bhw',
    UserRole.nurse: '/nurse',
    UserRole.admin: '/admin',
  };
  final home = roots[role]!;
  for (final root in roots.values) {
    if (root == home) continue;
    if (location == root || location.startsWith('$root/')) return home;
  }
  return null;
}

class _RouterNotifier extends ChangeNotifier {
  final Ref _ref;

  _RouterNotifier(this._ref) {
    _ref.listen<AsyncValue<AppUser?>>(
      authStateProvider,
      (_, _) => notifyListeners(),
    );
    _ref.listen<bool>(adminOtpVerifiedProvider, (_, _) => notifyListeners());
  }
}

class _SplashScreen extends ConsumerStatefulWidget {
  const _SplashScreen();

  @override
  ConsumerState<_SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<_SplashScreen> {
  Timer? _safetyTimer;

  @override
  void initState() {
    super.initState();
    // Fallback timer: if router redirect hasn't navigated after 1000ms, force transition
    _safetyTimer = Timer(const Duration(milliseconds: 1000), () {
      if (mounted) _fallbackNavigate();
    });
  }

  @override
  void dispose() {
    _safetyTimer?.cancel();
    super.dispose();
  }

  Future<void> _fallbackNavigate() async {
    try {
      final onboardingComplete = await ref
          .read(authServiceProvider)
          .isOnboardingComplete()
          .timeout(const Duration(seconds: 1), onTimeout: () => false);

      if (!mounted) return;
      if (!onboardingComplete) {
        context.go('/onboarding');
        return;
      }

      final user = ref.read(authStateProvider).valueOrNull;
      if (user == null) {
        context.go('/login');
      } else {
        context.go(_homeForRole(user.role));
      }
    } catch (_) {
      if (mounted) context.go('/onboarding');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            PacketCareLogo(
              size: 76,
              title: 'PACKET CARE',
              subtitle: 'Maternal & Child Health Care',
              variant: PacketCareLogoVariant.vertical,
              isDarkBackground: isDark,
            ),
            const SizedBox(height: 36),
            SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                valueColor: AlwaysStoppedAnimation<Color>(
                  isDark ? AppColors.primary : AppColors.primaryDark,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> markOnboardingComplete() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.onboardingCompleteKey, true);
  } catch (_) {}
}
