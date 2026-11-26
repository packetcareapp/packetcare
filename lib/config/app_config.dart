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

  /// Sample-data (demo) / offline fallback build.
  ///
  /// Release builds use Supabase when configured. When server credentials
  /// are not provided at build time (e.g. standalone APK installation),
  /// the app safely falls back to offline local storage and mock data so
  /// it never hangs or crashes on launch.
  static const bool useMockData = bool.hasEnvironment('USE_MOCK_DATA')
      ? bool.fromEnvironment('USE_MOCK_DATA')
      : (!kReleaseMode ||
          supabaseUrl == 'YOUR_SUPABASE_URL' ||
          supabaseAnonKey == 'YOUR_SUPABASE_ANON_KEY');

  static bool get isDemoBuild =>
      useMockData &&
      (supabaseUrl == 'YOUR_SUPABASE_URL' ||
          supabaseAnonKey == 'YOUR_SUPABASE_ANON_KEY');

  static bool get isSupabaseConfigured =>
      !useMockData &&
      supabaseUrl != 'YOUR_SUPABASE_URL' &&
      supabaseAnonKey != 'YOUR_SUPABASE_ANON_KEY';
}
