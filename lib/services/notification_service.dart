import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/app_config.dart';
import '../config/constants.dart';
import '../models/models.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  } catch (e) {
    debugPrint('Firebase background init skipped: $e');
  }
}

class NotificationService {
  static final _pushStreamController =
      StreamController<AppNotification>.broadcast();

  /// Real-time stream of all incoming push notifications (in-app heads up & real-time DB).
  static Stream<AppNotification> get pushStream => _pushStreamController.stream;

  static RealtimeChannel? _supabaseSubscription;
  static String? _currentSubscribedUserId;

  /// Global callback for when user taps on an in-app push banner or system notification.
  static void Function(AppNotification notif)? onNotificationTap;

  static FirebaseMessaging? get _messaging {
    try {
      return FirebaseMessaging.instance;
    } catch (_) {
      return null;
    }
  }

  /// Initialize push messaging system (Firebase Cloud Messaging + Supabase Realtime).
  static Future<void> initialize() async {
    // Web system: in-app realtime alerts only (no Firebase web config).
    if (kIsWeb) return;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }

      final messaging = _messaging;
      if (messaging != null) {
        FirebaseMessaging.onBackgroundMessage(
          firebaseMessagingBackgroundHandler,
        );

        final settings = await messaging.requestPermission(
          alert: true,
          badge: true,
          sound: true,
          provisional: false,
        );

        if (settings.authorizationStatus == AuthorizationStatus.authorized ||
            settings.authorizationStatus == AuthorizationStatus.provisional) {
          final token = await messaging.getToken();
          debugPrint('FCM Token registered: $token');
        }

        // Handle foreground notifications received while app is active
        FirebaseMessaging.onMessage.listen((RemoteMessage message) {
          debugPrint('Foreground FCM push message received: ${message.data}');
          final appNotif = _fromRemoteMessage(message);
          dispatchPushNotification(appNotif);
        });

        // Handle notification clicked from system tray
        FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
          debugPrint('Notification clicked from tray: ${message.data}');
          final appNotif = _fromRemoteMessage(message);
          if (onNotificationTap != null) {
            onNotificationTap!(appNotif);
          }
        });
      }
    } catch (e) {
      debugPrint('FCM initialization note: $e');
    }
  }

  /// Subscribes the active user to both FCM topic and Supabase Realtime table.
  static Future<void> subscribeToUser(String userId) async {
    if (userId.isEmpty) return;
    _currentSubscribedUserId = userId;

    await subscribeToUserTopic(userId);
    await subscribeToSupabaseRealtime(userId);
  }

  /// Subscribes to FCM topic `user_$userId`.
  static Future<void> subscribeToUserTopic(String userId) async {
    try {
      final messaging = _messaging;
      if (messaging != null) {
        await messaging.subscribeToTopic('user_$userId');
      }
    } catch (e) {
      debugPrint('FCM topic subscribe skipped: $e');
    }
  }

  /// Subscribes to Supabase Realtime Postgres changes for active user notifications.
  static Future<void> subscribeToSupabaseRealtime(String userId) async {
    if (AppConfig.useMockData || !AppConfig.isSupabaseConfigured) return;

    try {
      if (_supabaseSubscription != null) {
        await _supabaseSubscription?.unsubscribe();
        _supabaseSubscription = null;
      }

      _supabaseSubscription = Supabase.instance.client
          .channel('public:notifications:user_$userId')
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'notifications',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'user_id',
              value: userId,
            ),
            callback: (payload) {
              debugPrint(
                'Supabase Realtime notification insert received: ${payload.newRecord}',
              );
              final record = payload.newRecord;
              if (record.isNotEmpty) {
                try {
                  final notif = AppNotification.fromJson(record);
                  dispatchPushNotification(notif);
                } catch (err) {
                  debugPrint(
                    'Failed to parse realtime notification payload: $err',
                  );
                }
              }
            },
          );

      _supabaseSubscription?.subscribe();
      debugPrint(
        'Subscribed to Supabase Realtime notifications for user: $userId',
      );
    } catch (e) {
      debugPrint('Supabase Realtime subscription note: $e');
    }
  }

  /// Unsubscribes current user from realtime listeners.
  static Future<void> unsubscribe() async {
    if (_currentSubscribedUserId != null) {
      try {
        final messaging = _messaging;
        if (messaging != null) {
          await messaging.unsubscribeFromTopic(
            'user_$_currentSubscribedUserId',
          );
        }
      } catch (_) {}
    }

    if (_supabaseSubscription != null) {
      try {
        await _supabaseSubscription?.unsubscribe();
        _supabaseSubscription = null;
      } catch (_) {}
    }

    _currentSubscribedUserId = null;
  }

  /// Dispatches an in-app real-time push notification across the app with tactile haptics.
  static void dispatchPushNotification(AppNotification notification) {
    try {
      HapticFeedback.heavyImpact();
    } catch (_) {}

    debugPrint(
      '🔔 DISPATCHING REAL-TIME PUSH: "${notification.title}" - ${notification.message}',
    );
    if (!_pushStreamController.isClosed) {
      _pushStreamController.add(notification);
    }
  }

  /// Convenience trigger to send a simulated real-time push notification (for UI testing & demos).
  static void sendTestPush({
    required String userId,
    String? title,
    String? message,
    NotificationType type = NotificationType.reminder,
    String? childId,
  }) {
    final notif = AppNotification(
      id: 'test_push_${DateTime.now().millisecondsSinceEpoch}',
      userId: userId,
      childId: childId,
      title: title ?? '🔔 Routine Immunization Push',
      message:
          message ??
          'Barangay Puyat Health Center reminder: Upcoming vaccination session is scheduled for this week.',
      type: type,
      isRead: false,
      sentAt: DateTime.now(),
      createdAt: DateTime.now(),
    );

    dispatchPushNotification(notif);
  }

  static AppNotification _fromRemoteMessage(RemoteMessage message) {
    final notification = message.notification;
    final data = message.data;

    final title =
        notification?.title ??
        data['title']?.toString() ??
        'Packet Care Notification';
    final body =
        notification?.body ??
        data['message']?.toString() ??
        data['body']?.toString() ??
        'New real-time alert';

    final typeStr =
        data['notification_type']?.toString() ?? data['type']?.toString();

    final childId = data['child_id']?.toString() ?? data['childId']?.toString();

    final userId =
        data['user_id']?.toString() ??
        data['userId']?.toString() ??
        _currentSubscribedUserId ??
        '';

    return AppNotification(
      id: message.messageId ?? 'fcm_${DateTime.now().millisecondsSinceEpoch}',
      userId: userId,
      childId: childId,
      title: title,
      message: body,
      type: _parseNotificationType(typeStr),
      isRead: false,
      sentAt: message.sentTime ?? DateTime.now(),
      createdAt: DateTime.now(),
    );
  }

  static NotificationType _parseNotificationType(String? value) {
    switch (value?.toLowerCase()) {
      case 'due':
        return NotificationType.due;
      case 'overdue':
        return NotificationType.overdue;
      case 'update':
        return NotificationType.update;
      case 'system':
        return NotificationType.system;
      default:
        return NotificationType.reminder;
    }
  }
}
