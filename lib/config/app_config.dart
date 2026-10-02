class AppConfig {
  static const String appName = 'Barangay Puyat';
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
  static const bool useMockData = bool.fromEnvironment(
    'USE_MOCK_DATA',
    defaultValue: true,
  );
  static bool get isSupabaseConfigured =>
      !useMockData &&
      supabaseUrl != 'YOUR_SUPABASE_URL' &&
      supabaseAnonKey != 'YOUR_SUPABASE_ANON_KEY';
}
