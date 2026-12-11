import 'package:flutter_test/flutter_test.dart';
import 'package:paket_care/config/app_config.dart';

void main() {
  group('mock data build policy', () {
    test('production defaults to real authentication', () {
      expect(
        AppConfig.resolveMockDataMode(
          explicitOverride: null,
          isReleaseMode: true,
        ),
        isFalse,
      );
    });

    test('debug builds also default to real authentication', () {
      expect(
        AppConfig.resolveMockDataMode(
          explicitOverride: null,
          isReleaseMode: false,
        ),
        isFalse,
      );
    });

    test('test-fixture override only enables mock mode outside release builds', () {
      expect(
        AppConfig.resolveMockDataMode(
          explicitOverride: true,
          isReleaseMode: true,
        ),
        isFalse,
      );
      expect(
        AppConfig.resolveMockDataMode(
          explicitOverride: true,
          isReleaseMode: false,
        ),
        isTrue,
      );
      expect(
        AppConfig.resolveMockDataMode(
          explicitOverride: false,
          isReleaseMode: false,
        ),
        isFalse,
      );
    });
  });

  group('production configuration', () {
    test('release build reports missing server credentials', () {
      expect(
        AppConfig.productionReadinessIssues(
          isReleaseMode: true,
          supabaseUrl: 'YOUR_SUPABASE_URL',
          supabaseAnonKey: 'YOUR_SUPABASE_ANON_KEY',
          explicitMockDataOverride: null,
        ),
        containsAll(['SUPABASE_URL', 'SUPABASE_ANON_KEY']),
      );
    });

    test('release fixture override is rejected for production', () {
      expect(
        AppConfig.productionReadinessIssues(
          isReleaseMode: true,
          supabaseUrl: 'https://project.supabase.co',
          supabaseAnonKey: 'valid-publishable-key',
          explicitMockDataOverride: true,
        ),
        contains('ENABLE_TEST_FIXTURES=true'),
      );
    });

    test('configured release build is ready', () {
      expect(
        AppConfig.productionReadinessIssues(
          isReleaseMode: true,
          supabaseUrl: 'https://project.supabase.co',
          supabaseAnonKey: 'valid-publishable-key',
          explicitMockDataOverride: false,
        ),
        isEmpty,
      );
    });
  });
}
