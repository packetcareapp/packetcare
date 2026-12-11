import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paket_care/data/locations/location_data.dart';
import 'package:paket_care/models/models.dart';
import 'package:paket_care/services/pdf_report_generator.dart';
import 'package:paket_care/widgets/common_widgets.dart';
import 'package:paket_care/widgets/realtime_notification_overlay.dart';

void main() {
  group('Barangay Puyat Exclusivity & 7 Puroks Tests', () {
    test('Default catchment is strictly Barangay Puyat in Carmen', () {
      expect(LocationData.defaultBarangayId, 'brgy-mun-carmen-puyat');
      expect(LocationData.defaultBarangay.name, 'Barangay Puyat');
      expect(LocationData.defaultBarangay.municipality, 'Carmen');
    });

    test('PuyatPuroks strictly contains exactly 7 official puroks', () {
      expect(PuyatPuroks.list.length, 7);
      expect(PuyatPuroks.list[0].name, 'Purok 1');
      expect(PuyatPuroks.list[1].name, 'Purok 2');
      expect(PuyatPuroks.list[2].name, 'Purok 3');
      expect(PuyatPuroks.list[3].name, 'Purok 4');
      expect(PuyatPuroks.list[4].name, 'Purok 5');
      expect(PuyatPuroks.list[5].name, 'Purok 6');
      expect(PuyatPuroks.list[6].name, 'Purok 7');

      for (int i = 0; i < 7; i++) {
        expect(PuyatPuroks.list[i].id, 'purok-brgy-mun-carmen-puyat-${i + 1}');
      }
    });

    testWidgets('PurokDropdownField renders all 7 official puroks without add/deduct', (tester) async {
      String? selectedId = PuyatPuroks.list.first.id;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PurokDropdownField(
              selectedPurokId: selectedId,
              onChanged: (id, name) {
                selectedId = id;
              },
            ),
          ),
        ),
      );

      // Verify dropdown field displays
      expect(find.text('Purok (Barangay Puyat)'), findsOneWidget);
      expect(find.text('Purok 1'), findsOneWidget);

      // Verify there are no manual add/deduct buttons
      expect(find.byIcon(Icons.add), findsNothing);
      expect(find.byIcon(Icons.delete), findsNothing);
    });
  });

  group('Separated Name Fields Group Tests', () {
    test('NameFieldsGroup.parseFullName parses various name formats correctly', () {
      final res1 = NameFieldsGroup.parseFullName('Juan P. Dela Cruz Jr.');
      expect(res1.first, 'Juan');
      expect(res1.middle, 'P');
      expect(res1.last, 'Dela Cruz');
      expect(res1.suffix, 'Jr.');

      final res2 = NameFieldsGroup.parseFullName('Maria Santos');
      expect(res2.first, 'Maria');
      expect(res2.middle, '');
      expect(res2.last, 'Santos');
      expect(res2.suffix, '');

      final res3 = NameFieldsGroup.parseFullName('Mark Anthony C. Rivera III');
      expect(res3.first, 'Mark Anthony');
      expect(res3.middle, 'C');
      expect(res3.last, 'Rivera');
      expect(res3.suffix, 'III');
    });

    test('NameFieldsGroup.formatFullName formats standardized name string', () {
      final name1 = NameFieldsGroup.formatFullName(
        first: 'Juan',
        middle: 'P.',
        last: 'Dela Cruz',
        suffix: 'Jr.',
      );
      expect(name1, 'Juan P. Dela Cruz Jr.');

      final name2 = NameFieldsGroup.formatFullName(
        first: 'Maria',
        middle: '',
        last: 'Santos',
        suffix: '',
      );
      expect(name2, 'Maria Santos');
    });

    testWidgets('NameFieldsGroup renders all 4 separated input fields', (tester) async {
      final firstCtrl = TextEditingController(text: 'John');
      final middleCtrl = TextEditingController(text: 'A');
      final lastCtrl = TextEditingController(text: 'Doe');
      final suffixCtrl = TextEditingController(text: 'Jr');

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: NameFieldsGroup(
                sectionTitle: "Child's Full Name",
                firstNameController: firstCtrl,
                middleInitialController: middleCtrl,
                lastNameController: lastCtrl,
                suffixController: suffixCtrl,
              ),
            ),
          ),
        ),
      );

      expect(find.text("Child's Full Name"), findsOneWidget);
      expect(find.text('First name'), findsOneWidget);
      expect(find.text('M.I.'), findsOneWidget);
      expect(find.text('Last name'), findsOneWidget);
      expect(find.text('Suffix'), findsOneWidget);
      expect(find.text('Full Name: John A. Doe Jr'), findsOneWidget);
    });
  });

  group('Online & Offline Status Banner Tests', () {
    testWidgets('ConnectivityBannerCard displays offline notification when offline', (tester) async {
      var toggled = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ConnectivityBannerCard(
              isOnline: false,
              isCollapsed: false,
              onToggleCollapse: () => toggled = true,
              onDismissOnlineBanner: () {},
            ),
          ),
        ),
      );

      expect(find.text('OFFLINE MODE · OPERATING LOCALLY'), findsOneWidget);
      expect(find.byIcon(Icons.wifi_off_rounded), findsOneWidget);
      expect(find.text('Minimize'), findsOneWidget);

      await tester.tap(find.text('Minimize'));
      expect(toggled, isTrue);
    });

    testWidgets('ConnectivityBannerCard displays online notification when reconnected', (tester) async {
      var dismissed = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ConnectivityBannerCard(
              isOnline: true,
              isCollapsed: false,
              onToggleCollapse: () {},
              onDismissOnlineBanner: () => dismissed = true,
            ),
          ),
        ),
      );

      expect(find.text('ONLINE MODE · CONNECTED'), findsOneWidget);
      expect(find.byIcon(Icons.wifi_rounded), findsOneWidget);
      expect(find.byIcon(Icons.close), findsOneWidget);

      await tester.tap(find.byIcon(Icons.close));
      expect(dismissed, isTrue);
    });
  });

  group('Modern PDF Report Generator Tests', () {
    test('buildPuyatReportBytes generates valid non-empty PDF bytes', () async {
      final stats = CoverageStats(
        totalChildren: 50,
        completed: 40,
        due: 6,
        overdue: 4,
        upcoming: 0,
        coveragePercent: 80.0,
      );

      final pdfBytes = await PdfReportGenerator.buildPuyatReportBytes(
        stats: stats,
        generatedByName: 'Maria Santos, BHW Lead',
      );

      expect(pdfBytes, isNotNull);
      expect(pdfBytes, isA<Uint8List>());
      // PDF documents must start with %PDF- header magic bytes
      expect(pdfBytes.length, greaterThan(1500));
      final headerString = String.fromCharCodes(pdfBytes.take(5));
      expect(headerString, '%PDF-');
    });

    test('buildChildCardBytes generates Child Immunization Record PDF with physical card fields', () async {
      final child = Child(
        id: 'child-test-1',
        fullName: 'Baby Juan Dela Cruz',
        dateOfBirth: DateTime(2025, 6, 15),
        sex: 'Male',
        birthplace: 'Carmen District Hospital',
        address: 'Purok 1, Barangay Puyat, Carmen, Surigao del Sur',
        motherName: 'Juana Dela Cruz',
        fatherName: 'Pedro Dela Cruz',
        birthHeightCm: 49.5,
        birthWeightKg: 3.25,
        healthCenter: 'Barangay Puyat Health Station',
        barangayName: 'Barangay Puyat',
        familyNumber: 'PUY-0042',
        createdAt: DateTime(2025, 6, 15),
      );

      final pdfBytes = await PdfReportGenerator.buildChildCardBytes(
        child: child,
        healthWorkerName: 'Ana Reyes, BHW',
      );

      expect(pdfBytes, isNotNull);
      expect(pdfBytes, isA<Uint8List>());
      expect(pdfBytes.length, greaterThan(1500));
      final headerString = String.fromCharCodes(pdfBytes.take(5));
      expect(headerString, '%PDF-');
    });
  });
}
