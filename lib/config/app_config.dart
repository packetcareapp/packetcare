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
  static const String semaphoreApiKey = String.fromEnvironment(
    'SEMAPHORE_API_KEY',
    defaultValue: 'YOUR_SEMAPHORE_API_KEY',
  );

  /// Sample-data (demo) build.
  ///
  /// Release builds are production by default: no sample data and no demo
  /// accounts. A rehearsal build must opt in explicitly with
  /// `--dart-define=USE_MOCK_DATA=true`. Debug builds default to sample data.
  static const bool useMockData = bool.hasEnvironment('USE_MOCK_DATA')
      ? bool.fromEnvironment('USE_MOCK_DATA')
      : !kReleaseMode;

  static bool get isDemoBuild => useMockData;

  static bool get isSupabaseConfigured =>
      !useMockData &&
      supabaseUrl != 'YOUR_SUPABASE_URL' &&
      supabaseAnonKey != 'YOUR_SUPABASE_ANON_KEY';
}
