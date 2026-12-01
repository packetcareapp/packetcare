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

    test('debug builds keep the development mock data default', () {
      expect(
        AppConfig.resolveMockDataMode(
          explicitOverride: null,
          isReleaseMode: false,
        ),
        isTrue,
      );
    });

    test('an explicit build setting overrides the default', () {
      expect(
        AppConfig.resolveMockDataMode(
          explicitOverride: true,
          isReleaseMode: true,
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

    test('release mock override is rejected for production', () {
      expect(
        AppConfig.productionReadinessIssues(
          isReleaseMode: true,
          supabaseUrl: 'https://project.supabase.co',
          supabaseAnonKey: 'valid-publishable-key',
          explicitMockDataOverride: true,
        ),
        contains('USE_MOCK_DATA=true'),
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
