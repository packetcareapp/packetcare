import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/constants.dart';
import '../providers/providers.dart';
import '../screens/admin/admin_screens.dart';
import '../screens/auth/auth_screens.dart';
import '../screens/bhw/bhw_screens.dart';
import '../screens/onboarding/onboarding_screen.dart';
import '../screens/parent/parent_screens.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

final routerProvider = Provider<GoRouter>((ref) {
  final authState = ref.watch(authStateProvider);

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/splash',
    redirect: (context, state) async {
      final location = state.matchedLocation;
      final isAuthRoute =
          location == '/login' ||
          location == '/register' ||
          location == '/forgot-password' ||
          location == '/onboarding' ||
          location == '/splash';

      if (location == '/splash') return null;

      final onboardingComplete = await ref
          .read(authServiceProvider)
          .isOnboardingComplete();
      if (!onboardingComplete && location != '/onboarding') {
        return '/onboarding';
      }

      return authState.when(
        loading: () => location == '/splash' ? null : '/splash',
        error: (_, _) => isAuthRoute ? null : '/login',
        data: (user) {
          if (user == null) {
            if (isAuthRoute || location == '/onboarding') return null;
            return '/login';
          }
          if (isAuthRoute ||
              location == '/onboarding' ||
              location == '/splash') {
            return _homeForRole(user.role);
          }
          return _guardRoleRoute(user.role, location);
        },
      );
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const _SplashScreen()),
      GoRoute(path: '/onboarding', builder: (_, _) => const OnboardingScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/register', builder: (_, _) => const RegisterScreen()),
      GoRoute(
        path: '/forgot-password',
        builder: (_, _) => const ForgotPasswordScreen(),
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
      GoRoute(
        path: '/parent/register-child',
        builder: (_, _) => const RegisterChildScreen(),
      ),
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
        builder: (_, _) => const RegisterChildScreen(isBhw: true),
      ),
      GoRoute(path: '/bhw/records', redirect: (_, _) => '/bhw/children'),
      GoRoute(
        path: '/bhw/search',
        builder: (_, state) => SearchChildScreen(
          isPicker: state.uri.queryParameters['picker'] == 'true',
        ),
      ),
      GoRoute(
        path: '/bhw/record-vaccination',
        builder: (_, state) => RecordVaccinationScreen(
          childId: state.uri.queryParameters['childId'],
          vaccineId: state.uri.queryParameters['vaccineId'],
        ),
      ),
      GoRoute(
        path: '/bhw/update/:id',
        builder: (_, state) =>
            UpdateRecordScreen(childId: state.pathParameters['id']!),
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
    case UserRole.admin:
      return '/admin';
    case UserRole.parent:
      return '/parent';
  }
}

String? _guardRoleRoute(UserRole role, String location) {
  if (role == UserRole.parent && location.startsWith('/bhw')) return '/parent';
  if (role == UserRole.parent && location.startsWith('/admin')) {
    return '/parent';
  }
  if (role == UserRole.bhw && location.startsWith('/admin')) return '/bhw';
  if (role == UserRole.bhw && location.startsWith('/parent')) return '/bhw';
  if (role == UserRole.admin && location.startsWith('/parent')) return '/admin';
  if (role == UserRole.admin && location.startsWith('/bhw')) return '/admin';
  return null;
}

class _SplashScreen extends ConsumerStatefulWidget {
  const _SplashScreen();

  @override
  ConsumerState<_SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<_SplashScreen> {
  @override
  void initState() {
    super.initState();
    _resolve();
  }

  Future<void> _resolve() async {
    await Future.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;

    final onboardingComplete = await ref
        .read(authServiceProvider)
        .isOnboardingComplete();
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
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}

Future<void> markOnboardingComplete() async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool(AppConstants.onboardingCompleteKey, true);
}
