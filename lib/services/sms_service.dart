import 'package:http/http.dart' as http;

import '../config/app_config.dart';

class SmsService {
  static const _baseUrl = 'https://api.semaphore.co/api/v4/messages';

  Future<bool> sendReminder({
    required String phoneNumber,
    required String message,
  }) async {
    if (AppConfig.semaphoreApiKey == 'YOUR_SEMAPHORE_API_KEY') {
      return true; // Mock success when API not configured
    }

    try {
      final response = await http.post(
        Uri.parse(_baseUrl),
        body: {
          'apikey': AppConfig.semaphoreApiKey,
          'number': phoneNumber,
          'message': message,
        },
      );
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<bool> sendVaccineReminder({
    required String phoneNumber,
    required String childName,
    required String vaccineName,
    required int daysOverdue,
  }) async {
    final message = daysOverdue > 0
        ? 'PACKET CARE: $childName missed $vaccineName ($daysOverdue days overdue). Please visit your BHW.'
        : 'PACKET CARE: Reminder - $vaccineName for $childName is due soon. Please schedule vaccination.';
    return sendReminder(phoneNumber: phoneNumber, message: message);
  }
}
