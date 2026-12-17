import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paket_care/config/app_theme.dart';
import 'package:paket_care/config/constants.dart';
import 'package:paket_care/models/models.dart';
import 'package:paket_care/services/auth_service.dart';
import 'package:paket_care/services/notification_service.dart';
import 'package:paket_care/widgets/common_widgets.dart';
import 'package:paket_care/widgets/realtime_notification_overlay.dart';

void main() {
  group('Real-Time Push Notification Unit Tests', () {
    test('AppNotification toJson and fromJson roundtrip serialization', () {
      final now = DateTime.now();
      final notif = AppNotification(
        id: 'notif-101',
        userId: 'user-parent-1',
        childId: 'child-1',
        title: 'Pentavalent Due Soon',
        message: 'Sofia Santos is due for Pentavalent dose 2.',
        type: NotificationType.due,
        isRead: false,
        sentAt: now,
        createdAt: now,
      );

      final json = notif.toJson();
      expect(json['id'], 'notif-101');
      expect(json['user_id'], 'user-parent-1');
      expect(json['child_id'], 'child-1');
      expect(json['title'], 'Pentavalent Due Soon');
      expect(json['notification_type'], 'due');
      expect(json['status'], 'unread');

      final reconstructed = AppNotification.fromJson(json);
      expect(reconstructed.id, notif.id);
      expect(reconstructed.userId, notif.userId);
      expect(reconstructed.childId, notif.childId);
      expect(reconstructed.title, notif.title);
      expect(reconstructed.message, notif.message);
      expect(reconstructed.type, NotificationType.due);
      expect(reconstructed.isRead, false);
    });

    test('AppNotification copyWith creates accurate updated clones', () {
      final notif = AppNotification(
        id: 'n1',
        userId: 'u1',
        title: 'Original Title',
        message: 'Original Message',
        type: NotificationType.reminder,
        createdAt: DateTime.now(),
      );

      final updated = notif.copyWith(title: 'Updated Title', isRead: true);

      expect(updated.id, 'n1');
      expect(updated.title, 'Updated Title');
      expect(updated.message, 'Original Message');
      expect(updated.isRead, true);
    });

    test(
      'NotificationService.pushStream emits dispatched notifications',
      () async {
        final completer = Completer<AppNotification>();
        final sub = NotificationService.pushStream.listen(completer.complete);
        addTearDown(sub.cancel);

        final testNotif = AppNotification(
          id: 'stream-test-1',
          userId: 'parent-123',
          childId: 'child-456',
          title: 'Stream Alert',
          message: 'Testing stream broadcast delivery',
          type: NotificationType.update,
          createdAt: DateTime.now(),
        );

        NotificationService.dispatchPushNotification(testNotif);

        final received = await completer.future.timeout(
          const Duration(seconds: 2),
        );
        expect(received.id, 'stream-test-1');
        expect(received.title, 'Stream Alert');
        expect(received.message, 'Testing stream broadcast delivery');
        expect(received.type, NotificationType.update);
      },
    );

    test(
      'NotificationService.sendTestPush helper triggers pushStream',
      () async {
        final completer = Completer<AppNotification>();
        final sub = NotificationService.pushStream.listen(completer.complete);
        addTearDown(sub.cancel);

        NotificationService.sendTestPush(
          userId: 'parent-test',
          title: 'Custom Test Push',
          message: 'Simulated reminder message',
          type: NotificationType.reminder,
        );

        final received = await completer.future.timeout(
          const Duration(seconds: 2),
        );
        expect(received.title, 'Custom Test Push');
        expect(received.message, 'Simulated reminder message');
        expect(received.userId, 'parent-test');
      },
    );

    test('NotificationService emits a notification ID only once', () async {
      var emissionCount = 0;
      final sub = NotificationService.pushStream.listen((_) {
        emissionCount++;
      });
      addTearDown(sub.cancel);

      final notification = AppNotification(
        id: 'dedupe-notification-1',
        userId: 'parent-test',
        title: 'Duplicate delivery',
        message: 'Arrived from FCM and Realtime',
        type: NotificationType.reminder,
        createdAt: DateTime.now(),
      );

      NotificationService.dispatchPushNotification(notification);
      NotificationService.dispatchPushNotification(notification);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(emissionCount, 1);
    });

    test('NotificationService exposes Android heads-up popup payload', () {
      final notification = AppNotification(
        id: 'heads-up-test',
        userId: 'parent-test',
        title: 'Dose overdue',
        message: 'BCG dose needs attention.',
        type: NotificationType.overdue,
        createdAt: DateTime.now(),
      );

      final payload = NotificationService.androidPopupPayload(notification);
      expect(payload.title, 'Dose overdue');
      expect(payload.body, 'BCG dose needs attention.');
      expect(payload.channelId, 'packetcare_alerts');
      expect(payload.importance, 'high');
    });

    test(
      'DataRepository.createNotification adds notification and broadcasts to pushStream',
      () async {
        final completer = Completer<AppNotification>();
        final sub = NotificationService.pushStream.listen(completer.complete);
        addTearDown(sub.cancel);

        final repo = DataRepository();
        final created = await repo.createNotification(
          userId: 'user-parent-1',
          childId: 'child-1',
          title: 'Vaccine Administered: Sofia Santos',
          message: 'BCG was administered at Barangay Puyat Health Center.',
          type: NotificationType.update,
        );

        expect(created.title, 'Vaccine Administered: Sofia Santos');
        expect(created.userId, 'user-parent-1');

        final broadcasted = await completer.future.timeout(
          const Duration(seconds: 2),
        );
        expect(broadcasted.id, created.id);
        expect(broadcasted.title, created.title);

        // Verify that getNotifications contains the newly created notification
        final notifs = await repo.getNotifications('user-parent-1');
        expect(notifs.any((n) => n.id == created.id), isTrue);
      },
    );
  });

  group('RealtimeNotificationOverlay Widget Tests', () {
    testWidgets(
      'RealtimeNotificationOverlay renders in-app heads-up banner on stream push',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: const RealtimeNotificationOverlay(
              child: Scaffold(
                body: Center(child: Text('Underlying Screen Content')),
              ),
            ),
          ),
        );

        expect(find.text('Underlying Screen Content'), findsOneWidget);
        expect(find.text('Live Defaulter Alert'), findsNothing);

        // Dispatch notification
        NotificationService.dispatchPushNotification(
          AppNotification(
            id: 'widget-notif-1',
            userId: 'user-parent-1',
            childId: 'child-1',
            title: 'Live Defaulter Alert',
            message: 'Miguel Santos is 14 days overdue for IPV dose.',
            type: NotificationType.overdue,
            createdAt: DateTime.now(),
          ),
        );

        // Advance frames for slide-down animation
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(find.text('Live Defaulter Alert'), findsOneWidget);
        expect(
          find.text('Miguel Santos is 14 days overdue for IPV dose.'),
          findsOneWidget,
        );
        expect(find.text('PACKET CARE • OVERDUE ALERT'), findsOneWidget);
        expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);

        // Tap close button to dismiss
        final closeButton = find.byTooltip('Dismiss notification');
        expect(closeButton, findsOneWidget);
        await tester.tap(closeButton);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(find.text('Live Defaulter Alert'), findsNothing);
      },
    );

    testWidgets('RealtimeNotificationOverlay handles tap on banner', (
      tester,
    ) async {
      AppNotification? tappedNotif;
      NotificationService.onNotificationTap = (notif) {
        tappedNotif = notif;
      };

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const RealtimeNotificationOverlay(
            child: Scaffold(body: Center(child: Text('Home Screen'))),
          ),
        ),
      );

      NotificationService.dispatchPushNotification(
        AppNotification(
          id: 'tap-notif-1',
          userId: 'user-parent-1',
          childId: 'child-2',
          title: 'Vaccine Reminder',
          message: 'Dose due tomorrow at Barangay Puyat Post.',
          type: NotificationType.due,
          createdAt: DateTime.now(),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('Vaccine Reminder'), findsOneWidget);

      // Tap on the banner
      await tester.tap(find.text('Vaccine Reminder'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(tappedNotif, isNotNull);
      expect(tappedNotif!.id, 'tap-notif-1');
      expect(tappedNotif!.title, 'Vaccine Reminder');
    });

    testWidgets(
      'CompactCounter renders safely in Row without ParentDataWidget error',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Row(
                children: [
                  Expanded(
                    child: CompactCounter(
                      label: 'Completed',
                      count: 10,
                      color: AppColors.success,
                    ),
                  ),
                  CompactCounter(label: 'Due', count: 2, expand: true),
                ],
              ),
            ),
          ),
        );

        expect(find.text('Completed'), findsOneWidget);
        expect(find.text('10'), findsOneWidget);
        expect(find.text('Due'), findsOneWidget);
        expect(find.text('2'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
