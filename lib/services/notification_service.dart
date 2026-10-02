import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../config/app_config.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
}

class NotificationService {
  static final _messaging = FirebaseMessaging.instance;

  static Future<void> initialize() async {
    if (AppConfig.useMockData) return;

    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      final settings = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      if (settings.authorizationStatus == AuthorizationStatus.authorized) {
        final token = await _messaging.getToken();
        debugPrint('FCM Token: $token');
      }

      FirebaseMessaging.onMessage.listen((message) {
        debugPrint('Foreground notification: ${message.notification?.title}');
      });

      FirebaseMessaging.onMessageOpenedApp.listen((message) {
        debugPrint('Notification opened: ${message.data}');
      });
    } catch (e) {
      debugPrint('FCM init skipped: $e');
    }
  }

  static Future<void> subscribeToUserTopic(String userId) async {
    if (AppConfig.useMockData) return;
    try {
      await _messaging.subscribeToTopic('user_$userId');
    } catch (_) {}
  }
}
