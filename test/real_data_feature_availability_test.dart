import 'package:flutter_test/flutter_test.dart';
import 'package:paket_care/config/app_config.dart';
import 'package:paket_care/services/auth_service.dart';

void main() {
  test(
    'unsupported real-data collections do not pretend to be empty',
    skip: !AppConfig.isSupabaseConfigured,
    () async {
      final repository = DataRepository();

      await expectLater(
        repository.getMunicipalRoadmap('mun-carmen'),
        throwsA(isA<UnsupportedError>()),
      );
      await expectLater(
        repository.getServiceRequests(),
        throwsA(isA<UnsupportedError>()),
      );
      await expectLater(
        repository.getAnnouncements(),
        throwsA(isA<UnsupportedError>()),
      );
    },
  );
}
