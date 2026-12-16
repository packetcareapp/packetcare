import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config/app_config.dart';
import 'config/app_theme.dart';
import 'providers/providers.dart';
import 'router/app_router.dart';
import 'services/auth_service.dart';
import 'services/notification_service.dart';
import 'widgets/realtime_notification_overlay.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) usePathUrlStrategy();

  if (kReleaseMode) {
    final configIssues = AppConfig.productionReadinessIssues(
      isReleaseMode: true,
      supabaseUrl: AppConfig.supabaseUrl,
      supabaseAnonKey: AppConfig.supabaseAnonKey,
      explicitMockDataOverride:
          const bool.hasEnvironment('ENABLE_TEST_FIXTURES')
          ? const bool.fromEnvironment('ENABLE_TEST_FIXTURES')
          : null,
    );
    if (configIssues.isNotEmpty) {
      debugPrint(
        'PacketCare production configuration incomplete: '
        '${configIssues.join(', ')}',
      );
    }
  }

  // Ensure system navigation bar and status bar are detected in edge-to-edge mode
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.dark,
      systemNavigationBarDividerColor: Colors.transparent,
    ),
  );

  if (AppConfig.isSupabaseConfigured) {
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      anonKey: AppConfig.supabaseAnonKey,
    );
  }

  // Initialize push notification services safely with timeout
  try {
    await NotificationService.initialize().timeout(
      const Duration(seconds: 2),
      onTimeout: () {
        debugPrint('NotificationService init timed out, continuing launch.');
      },
    );
  } catch (e) {
    debugPrint('NotificationService init error: $e');
  }

  // Wire global notification tap navigation
  NotificationService.onNotificationTap = (notif) {
    final navContext = rootNavigatorKey.currentContext;
    if (navContext != null) {
      try {
        if (notif.childId != null && notif.childId!.isNotEmpty) {
          GoRouter.of(navContext).push('/parent/child/${notif.childId}');
        } else {
          GoRouter.of(navContext).push('/parent/notifications');
        }
      } catch (e) {
        debugPrint('Notification navigation error: $e');
      }
    }
  };

  var initialThemeMode = ThemeMode.system;
  try {
    final prefs = await SharedPreferences.getInstance();
    initialThemeMode = ThemeModeNotifier.modeFromStoredValue(
      prefs.getString(ThemeModeNotifier.storageKey),
    );
  } catch (_) {}

  // Load offline persisted test fixtures only when test-fixture mode is enabled.
  if (AppConfig.useMockData) {
    try {
      await DataRepository().loadPersistedData().timeout(
        const Duration(seconds: 2),
        onTimeout: () => false,
      );
    } catch (_) {}
  }

  runApp(
    ProviderScope(
      overrides: [initialThemeModeProvider.overrideWithValue(initialThemeMode)],
      child: const PacketCareApp(),
    ),
  );
}

class PacketCareApp extends ConsumerWidget {
  const PacketCareApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Listen to realtime data changes and auto-invalidate providers
    ref.watch(realtimeDataSyncObserverProvider);
    ref.watch(realtimePushObserverProvider);

    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ref.watch(themeModeProvider),
      routerConfig: router,
      builder: (context, child) {
        return Overlay(
          initialEntries: [
            OverlayEntry(
              builder: (context) => Positioned.fill(
                child: RealtimeNotificationOverlay(
                  child: child ?? const SizedBox.shrink(),
                ),
              ),
            ),
          ],
        );
      },
      scrollBehavior: const ScrollBehavior().copyWith(
        overscroll: false,
        physics: const BouncingScrollPhysics(),
      ),
    );
  }
}

/// Backward-compatibility alias for [PacketCareApp].
typedef PaketCareApp = PacketCareApp;
