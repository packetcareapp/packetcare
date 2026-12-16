import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:paket_care/config/app_config.dart';
import 'package:paket_care/config/constants.dart';
import 'package:paket_care/models/models.dart';
import 'package:paket_care/services/auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final requests = <http.Request>[];

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://test.supabase.co',
      anonKey: 'test-key',
      httpClient: MockClient((request) async {
        requests.add(request);
        return http.Response('', 204, request: request);
      }),
    );
  });

  setUp(requests.clear);

  test(
    'child and schedules are sent together in one registration RPC',
    () async {
      final child = Child(
        id: 'child-id',
        registeredBy: 'bhw-id',
        fullName: 'Sample Child',
        dateOfBirth: DateTime.now().subtract(const Duration(days: 1)),
        sex: 'female',
        createdAt: DateTime(2026, 1, 1),
      );
      final actor = AppUser(
        id: 'bhw-id',
        fullName: 'Sample BHW',
        role: UserRole.bhw,
        createdAt: DateTime(2026, 1, 1),
      );
      const vaccine = Vaccine(
        id: 'vaccine-id',
        vaccineName: 'BCG',
        recommendedAge: 'At birth',
        doseNumber: 1,
        ageInDays: 0,
      );

      await DataRepository().registerChild(
        child: child,
        vaccines: const [vaccine],
        actor: actor,
      );

      expect(requests, hasLength(1));
      expect(
        requests.single.url.path,
        '/rest/v1/rpc/register_child_with_schedules',
      );

      final body = jsonDecode(requests.single.body) as Map<String, dynamic>;
      expect((body['p_child'] as Map<String, dynamic>)['id'], child.id);
      final schedules = body['p_schedules'] as List<dynamic>;
      expect(schedules, hasLength(1));
      expect((schedules.single as Map<String, dynamic>)['child_id'], child.id);
      expect(
        (schedules.single as Map<String, dynamic>)['vaccine_id'],
        vaccine.id,
      );
    },
    skip: AppConfig.useMockData ? 'Requires Supabase test mode' : false,
  );

  test(
    'registration fails when no active vaccine schedule can be created',
    () async {
      final child = Child(
        id: 'child-without-vaccines',
        registeredBy: 'bhw-id',
        fullName: 'Sample Child',
        dateOfBirth: DateTime.now().subtract(const Duration(days: 1)),
        sex: 'female',
        createdAt: DateTime(2026, 1, 1),
      );
      final actor = AppUser(
        id: 'bhw-id',
        fullName: 'Sample BHW',
        role: UserRole.bhw,
        createdAt: DateTime(2026, 1, 1),
      );

      await expectLater(
        DataRepository().registerChild(
          child: child,
          vaccines: const [],
          actor: actor,
        ),
        throwsA(isA<VaccinationValidationException>()),
      );
      expect(requests, isEmpty);
    },
  );
}
