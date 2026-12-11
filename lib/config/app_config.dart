import 'package:flutter/foundation.dart';

class AppConfig {
  static const String appName = 'Packet Care';
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'YOUR_SUPABASE_URL',
  );
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'YOUR_SUPABASE_ANON_KEY',
  );
  static const String passwordRecoveryRedirectUrl = String.fromEnvironment(
    'PASSWORD_RECOVERY_REDIRECT_URL',
    defaultValue: 'https://packetcare-health-system.vercel.app/reset-password',
  );
  static const String semaphoreApiKey = String.fromEnvironment(
    'SEMAPHORE_API_KEY',
    defaultValue: 'YOUR_SEMAPHORE_API_KEY',
  );

  static const bool _hasMockDataOverride = bool.hasEnvironment(
    'ENABLE_TEST_FIXTURES',
  );
  static const bool _mockDataOverride = bool.fromEnvironment(
    'ENABLE_TEST_FIXTURES',
  );

  /// Normal debug, profile, and release builds default to Supabase-only mode.
  /// Automated tests opt into fixtures with `--dart-define=ENABLE_TEST_FIXTURES=true`.
  static bool get useMockData => resolveMockDataMode(
    explicitOverride: _hasMockDataOverride ? _mockDataOverride : null,
    isReleaseMode: kReleaseMode,
  );

  @visibleForTesting
  static bool resolveMockDataMode({
    required bool? explicitOverride,
    required bool isReleaseMode,
  }) => !isReleaseMode && (explicitOverride ?? false);

  static bool get isDemoBuild =>
      useMockData &&
      (supabaseUrl == 'YOUR_SUPABASE_URL' ||
          supabaseAnonKey == 'YOUR_SUPABASE_ANON_KEY');

  static bool get isSupabaseConfigured =>
      !useMockData &&
      supabaseUrl != 'YOUR_SUPABASE_URL' &&
      supabaseAnonKey != 'YOUR_SUPABASE_ANON_KEY';

  static List<String> productionReadinessIssues({
    required bool isReleaseMode,
    required String supabaseUrl,
    required String supabaseAnonKey,
    required bool? explicitMockDataOverride,
  }) {
    if (!isReleaseMode) return const [];

    final issues = <String>[];
    if (supabaseUrl == 'YOUR_SUPABASE_URL' || supabaseUrl.trim().isEmpty) {
      issues.add('SUPABASE_URL');
    }
    if (supabaseAnonKey == 'YOUR_SUPABASE_ANON_KEY' ||
        supabaseAnonKey.trim().isEmpty) {
      issues.add('SUPABASE_ANON_KEY');
    }
    if (explicitMockDataOverride == true) {
      issues.add('ENABLE_TEST_FIXTURES=true');
    }
    return issues;
  }
}
