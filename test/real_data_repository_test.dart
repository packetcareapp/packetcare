import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:paket_care/config/app_config.dart';
import 'package:paket_care/data/mock/mock_data.dart';
import 'package:paket_care/models/models.dart';
import 'package:paket_care/services/auth_service.dart';
import 'package:paket_care/services/pdf_report_generator.dart';
import 'package:paket_care/services/sms_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test(
    'DataRepository reads fail clearly when Supabase is unconfigured',
    skip: AppConfig.useMockData
        ? 'Requires default real-data mode (omit ENABLE_TEST_FIXTURES)'
        : false,
    () async {
    expect(AppConfig.useMockData, isFalse);
    final repo = DataRepository();

    await expectLater(
      repo.getChildren(),
      throwsA(predicate((e) => e.toString().contains('not configured'))),
    );
    await expectLater(
      repo.getVaccines(),
      throwsA(predicate((e) => e.toString().contains('not configured'))),
    );
    await expectLater(
      repo.getUsers(),
      throwsA(predicate((e) => e.toString().contains('not configured'))),
    );
    await expectLater(
      repo.getNotifications('user-parent-1'),
      throwsA(predicate((e) => e.toString().contains('not configured'))),
    );
    await expectLater(
      repo.getCoverageStats(),
      throwsA(predicate((e) => e.toString().contains('not configured'))),
    );
    await expectLater(
      repo.getServiceRequests(),
      throwsA(predicate((e) => e.toString().contains('not configured'))),
    );
    await expectLater(
      repo.getAnnouncements(),
      throwsA(predicate((e) => e.toString().contains('not configured'))),
    );
  });

  test(
    'DataRepository writes never fall back to MockData when unconfigured',
    skip: AppConfig.useMockData
        ? 'Requires default real-data mode (omit ENABLE_TEST_FIXTURES)'
        : false,
    () async {
    final repo = DataRepository();
    final initialNotifCount = MockData.notifications.length;
    final initialReqCount = MockData.serviceRequests.length;
    final initialAnnCount = MockData.announcements.length;

    await expectLater(
      repo.createNotification(
        userId: 'u-1',
        title: 'Test',
        message: 'Should fail',
      ),
      throwsA(predicate((e) => e.toString().contains('not configured'))),
    );
    await expectLater(
      repo.createServiceRequest(
        residentId: 'u-1',
        residentName: 'Resident',
        type: ServiceRequestType.clinicAppointment,
        notes: 'Need checkup',
      ),
      throwsA(predicate((e) => e.toString().contains('not configured'))),
    );
    await expectLater(
      repo.createAnnouncement(
        title: 'Drive',
        content: 'Tomorrow',
        category: 'Schedule',
        authorName: 'Admin',
      ),
      throwsA(predicate((e) => e.toString().contains('not configured'))),
    );

    expect(MockData.notifications.length, initialNotifCount);
    expect(MockData.serviceRequests.length, initialReqCount);
    expect(MockData.announcements.length, initialAnnCount);
  });

  test(
    'loadPersistedData does not overwrite MockData in real-data mode',
    skip: AppConfig.useMockData
        ? 'Requires default real-data mode (omit ENABLE_TEST_FIXTURES)'
        : false,
    () async {
    final originalFirst = MockData.children.first.fullName;
    SharedPreferences.setMockInitialValues({
      'paketcare_persisted_children_v1': jsonEncode([
        MockData.children.first.copyWith(fullName: 'Persisted Fake').toJson(),
      ]),
    });

    await DataRepository().loadPersistedData();
    expect(MockData.children.first.fullName, originalFirst);
  });

  test('PdfReportGenerator does not silently read MockData when arguments are omitted', () async {
    final bytes = await PdfReportGenerator.buildPuyatReportBytes(
      children: const [],
      defaulters: const [],
    );
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');

    // When children is omitted, it must not pull MockData.children either.
    final omittedBytes = await PdfReportGenerator.buildPuyatReportBytes();
    expect(String.fromCharCodes(omittedBytes.take(5)), '%PDF-');
    // An empty report with 0 children is smaller/different from MockData report
    // and matches explicit empty children length closely.
    expect(omittedBytes.length, closeTo(bytes.length, 400));
  });

  test(
    'SmsService returns false when Semaphore API key is not configured',
    skip: AppConfig.useMockData
        ? 'Requires default real-data mode (omit ENABLE_TEST_FIXTURES)'
        : false,
    () async {
    final ok = await SmsService().sendReminder(
      phoneNumber: '09171234567',
      message: 'Reminder',
    );
    expect(ok, isFalse);
  });
}
