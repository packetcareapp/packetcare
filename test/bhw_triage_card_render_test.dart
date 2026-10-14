import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paket_care/models/models.dart';
import 'package:paket_care/widgets/common_widgets.dart';

void main() {
  group('ServiceRequest & Announcement Model Tests', () {
    test('ServiceRequest serializes and deserializes cleanly', () {
      final request = ServiceRequest(
        id: 'req-001',
        referenceNumber: 'PC-PUYAT-2026-9999',
        residentId: 'user-001',
        residentName: 'Juan Dela Cruz',
        contactNumber: '09171234567',
        purokName: 'Purok 3',
        childId: 'child-001',
        childName: 'Baby Juan',
        type: ServiceRequestType.vaccineCertificate,
        notes: 'Need certificate for enrollment',
        status: RequestStatus.processing,
        staffNotes: 'Reviewing records',
        assignedStaffName: 'Ana Reyes',
        submissionDate: DateTime(2026, 10, 1),
        lastUpdate: DateTime(2026, 10, 2),
      );

      final json = request.toJson();
      final copy = ServiceRequest.fromJson(json);

      expect(copy.id, 'req-001');
      expect(copy.referenceNumber, 'PC-PUYAT-2026-9999');
      expect(copy.residentName, 'Juan Dela Cruz');
      expect(copy.type, ServiceRequestType.vaccineCertificate);
      expect(copy.status, RequestStatus.processing);
      expect(copy.childName, 'Baby Juan');
    });

    test('BarangayAnnouncement serializes and deserializes cleanly', () {
      final ann = BarangayAnnouncement(
        id: 'ann-001',
        title: 'Immunization Alert',
        content: 'Measles catch-up next Monday at Puyat Health Station.',
        category: 'Health',
        priority: AnnouncementPriority.urgent,
        authorName: 'Admin',
        isPublished: true,
        createdAt: DateTime(2026, 10, 1),
      );

      final json = ann.toJson();
      final copy = BarangayAnnouncement.fromJson(json);

      expect(copy.id, 'ann-001');
      expect(copy.title, 'Immunization Alert');
      expect(copy.priority, AnnouncementPriority.urgent);
      expect(copy.isPublished, true);
    });
  });

  group('RequestStatus UI Component Tests', () {
    testWidgets('RequestStatusBadge renders correct label and style', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                RequestStatusBadge(status: RequestStatus.submitted),
                RequestStatusBadge(status: RequestStatus.processing),
                RequestStatusBadge(status: RequestStatus.ready),
                RequestStatusBadge(status: RequestStatus.completed),
                RequestStatusBadge(status: RequestStatus.rejected),
              ],
            ),
          ),
        ),
      );

      expect(find.text(RequestStatus.submitted.label), findsOneWidget);
      expect(find.text(RequestStatus.processing.label), findsOneWidget);
      expect(find.text(RequestStatus.ready.label), findsOneWidget);
      expect(find.text(RequestStatus.completed.label), findsOneWidget);
      expect(find.text(RequestStatus.rejected.label), findsOneWidget);
    });

    testWidgets('RequestStatusStepper shows full progress stages', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: RequestStatusStepper(status: RequestStatus.processing),
          ),
        ),
      );

      expect(find.text('Submitted'), findsOneWidget);
      expect(find.text('Processing'), findsOneWidget);
      expect(find.text('Ready'), findsOneWidget);
      expect(find.text('Completed'), findsOneWidget);
    });
  });
}
