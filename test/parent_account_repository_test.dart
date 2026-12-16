import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:paket_care/config/app_config.dart';
import 'package:paket_care/config/constants.dart';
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
        if (request.url.path == '/rest/v1/parent_directory') {
          return http.Response(
            jsonEncode([
              {
                'user_id': 'parent-id',
                'full_name': 'Sample Parent',
                'contact_number': '09171234567',
              },
            ]),
            200,
            request: request,
          );
        }
        return http.Response('[]', 200, request: request);
      }),
    );
  });

  setUp(requests.clear);

  test('parent account lookup returns only the directory projection', () async {
    final parents = await DataRepository().getParentDirectory();

    expect(parents, hasLength(1));
    expect(parents.single.id, 'parent-id');
    expect(parents.single.fullName, 'Sample Parent');
    expect(parents.single.contactNumber, '09171234567');
    expect(parents.single.role, UserRole.parent);
    expect(requests, hasLength(1));
    expect(requests.single.url.path, '/rest/v1/parent_directory');
    expect(
      requests.single.url.queryParameters['select'],
      'user_id,full_name,contact_number',
    );
  }, skip: AppConfig.useMockData ? 'Requires Supabase test mode' : false);
}
