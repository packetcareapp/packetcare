import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:paket_care/config/app_config.dart';
import 'package:paket_care/config/constants.dart';
import 'package:paket_care/models/models.dart';
import 'package:paket_care/services/auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    if (AppConfig.useMockData) return;
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      anonKey: AppConfig.supabaseAnonKey,
    );
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({
      AppConstants.currentUserKey: jsonEncode(
        AppUser(
          id: 'cached-user',
          fullName: 'Cached User',
          email: 'cached@example.com',
          role: UserRole.bhw,
          createdAt: DateTime(2026, 1, 1),
        ).toJson(),
      ),
    });
  });

  test(
    'a cached profile is not an authenticated user without a Supabase session',
    skip: AppConfig.useMockData
        ? 'Requires default real-data mode with test Supabase config'
        : false,
    () async {
      expect(AppConfig.isSupabaseConfigured, isTrue);
      expect(Supabase.instance.client.auth.currentUser, isNull);

      final currentUser = await AuthService().getCurrentUser();
      final preferences = await SharedPreferences.getInstance();

      expect(currentUser, isNull);
      expect(preferences.containsKey(AppConstants.currentUserKey), isFalse);
    },
  );
}
