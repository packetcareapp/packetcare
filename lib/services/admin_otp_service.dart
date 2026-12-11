import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/app_config.dart';
import '../models/models.dart';

enum OtpChannel { sms, email }

class OtpRequestResult {
  final String destination;
  final DateTime expiresAt;

  /// Demo builds only: there is no SMS/email gateway, so the code is shown
  /// on screen. Always null in production.
  final String? demoCode;

  const OtpRequestResult({
    required this.destination,
    required this.expiresAt,
    this.demoCode,
  });
}

class OtpException implements Exception {
  final String message;
  const OtpException(this.message);
  @override
  String toString() => message;
}

class OtpCooldownException extends OtpException {
  final Duration retryAfter;
  const OtpCooldownException(super.message, {required this.retryAfter});
}

/// Second sign-in step for administrator accounts: a 6-digit code sent by
/// SMS or email.
///
/// Production: the `admin-otp` Edge Function sends the code and the
/// `verify_admin_otp` RPC checks it. The database grants admin rights only
/// to a verified session, so skipping this screen gives no access.
/// Demo builds simulate the same rules locally.
class AdminOtpService {
  static const codeLength = 6;
  static const validFor = Duration(minutes: 5);
  static const resendAfter = Duration(seconds: 30);
  static const maxAttempts = 5;

  // Demo-build state.
  String? _code;
  DateTime? _expiresAt;
  DateTime? _lastSentAt;
  int _attempts = 0;
  final _random = Random.secure();

  static String maskPhone(String p) =>
      p.length <= 4 ? p : '${'•' * (p.length - 4)}${p.substring(p.length - 4)}';

  static String maskEmail(String e) {
    final at = e.indexOf('@');
    if (at <= 0) return e;
    final name = e.substring(0, at);
    return '${name[0]}${'•' * max(name.length - 1, 1)}${e.substring(at)}';
  }

  /// Destination for [channel], or null when the account has none.
  static String? destinationFor(AppUser admin, OtpChannel channel) {
    final value = channel == OtpChannel.sms ? admin.contactNumber : admin.email;
    return value == null || value.trim().isEmpty ? null : value.trim();
  }

  Future<OtpRequestResult> requestCode(
    AppUser admin,
    OtpChannel channel, {
    DateTime? now,
  }) async {
    final t = now ?? DateTime.now();
    final destination = destinationFor(admin, channel);
    if (destination == null) {
      throw OtpException(
        channel == OtpChannel.sms
            ? 'No mobile number on this account.'
            : 'No email address on this account.',
      );
    }

    if (!AppConfig.useMockData) {
      if (!AppConfig.isSupabaseConfigured) {
        throw const OtpException(
          'PacketCare server is not configured for this build.',
        );
      }
      try {
        final res = await Supabase.instance.client.functions.invoke(
          'admin-otp',
          body: {'channel': channel.name},
        );
        final data = res.data is Map ? res.data as Map : const {};
        if (res.status != 200) {
          throw OtpException(
            data['error'] as String? ?? 'The code could not be sent.',
          );
        }
        return OtpRequestResult(
          destination: data['destination'] as String? ?? '',
          expiresAt:
              DateTime.tryParse('${data['expires_at']}') ?? t.add(validFor),
        );
      } on FunctionException catch (e) {
        final message = _functionErrorMessage(e);
        if (e.status != 429) {
          throw OtpException(message);
        }
        final retryAfter = _retryAfterFromMessage(message);
        if (retryAfter != null) {
          throw OtpCooldownException(message, retryAfter: retryAfter);
        }
        throw OtpException(message);
      }
    }

    if (_lastSentAt != null && t.difference(_lastSentAt!) < resendAfter) {
      throw OtpCooldownException(
        'Please wait 30 seconds before requesting another code.',
        retryAfter: resendAfter - t.difference(_lastSentAt!),
      );
    }
    _code = List.generate(codeLength, (_) => _random.nextInt(10)).join();
    _expiresAt = t.add(validFor);
    _lastSentAt = t;
    _attempts = 0;
    return OtpRequestResult(
      destination: channel == OtpChannel.sms
          ? maskPhone(destination)
          : maskEmail(destination),
      expiresAt: _expiresAt!,
      demoCode: _code,
    );
  }

  /// True when the code is correct. Wrong codes return false; expired,
  /// missing or locked-out codes throw [OtpException].
  Future<bool> verify(String code, {DateTime? now}) async {
    final entered = code.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(entered)) {
      throw const OtpException('Enter the 6-digit code.');
    }

    if (!AppConfig.useMockData) {
      if (!AppConfig.isSupabaseConfigured) {
        throw const OtpException(
          'PacketCare server is not configured for this build.',
        );
      }
      try {
        final ok = await Supabase.instance.client.rpc(
          'verify_admin_otp',
          params: {'p_code': entered},
        );
        return ok == true;
      } on PostgrestException catch (e) {
        throw OtpException(e.message);
      }
    }

    final t = now ?? DateTime.now();
    if (_code == null || _expiresAt == null) {
      throw const OtpException('No active code. Request a new code.');
    }
    if (t.isAfter(_expiresAt!)) {
      throw const OtpException('This code has expired. Request a new code.');
    }
    if (_attempts >= maxAttempts) {
      throw const OtpException(
        'Too many incorrect attempts. Request a new code.',
      );
    }
    if (entered != _code) {
      _attempts++;
      return false;
    }
    _code = null; // single use
    return true;
  }

  /// Whether this session was already verified (e.g. after an app restart).
  Future<bool> isSessionVerified() async {
    if (AppConfig.useMockData || !AppConfig.isSupabaseConfigured) return false;
    try {
      final ok = await Supabase.instance.client.rpc('admin_session_verified');
      return ok == true;
    } catch (_) {
      return false;
    }
  }

  void reset() {
    _code = null;
    _expiresAt = null;
    _lastSentAt = null;
    _attempts = 0;
  }

  static String _functionErrorMessage(FunctionException error) {
    final details = error.details;
    if (details is Map) {
      final message = details['error'] ?? details['message'];
      if (message != null && message.toString().trim().isNotEmpty) {
        return message.toString();
      }
    } else if (details is String && details.trim().isNotEmpty) {
      return details;
    }
    return error.reasonPhrase ?? 'The code could not be sent.';
  }

  static Duration? _retryAfterFromMessage(String message) {
    final match = RegExp(
      r'Please wait (\d+) seconds? before requesting another code',
      caseSensitive: false,
    ).firstMatch(message);
    final seconds = int.tryParse(match?.group(1) ?? '');
    if (seconds == null || seconds <= 0) return null;
    return Duration(seconds: seconds);
  }
}
