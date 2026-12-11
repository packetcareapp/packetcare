import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../config/app_theme.dart';
import '../../providers/providers.dart';
import '../../services/admin_otp_service.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/layout_widgets.dart';

/// Second sign-in step for administrators: confirm a one-time code sent by
/// SMS or email.
class AdminOtpScreen extends ConsumerStatefulWidget {
  const AdminOtpScreen({super.key});

  @override
  ConsumerState<AdminOtpScreen> createState() => _AdminOtpScreenState();
}

class _AdminOtpScreenState extends ConsumerState<AdminOtpScreen> {
  final _codeController = TextEditingController();
  OtpChannel _channel = OtpChannel.sms;
  OtpRequestResult? _sent;
  String? _error;
  bool _busy = false;
  bool _showCooldownNotice = false;
  int _resendIn = 0;
  int _cooldownTotalSeconds = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    final user = ref.read(authStateProvider).value;
    if (user != null &&
        AdminOtpService.destinationFor(user, OtpChannel.sms) == null) {
      _channel = OtpChannel.email;
    }
    _checkExistingSession();
  }

  /// Production: a session verified earlier (before an app restart) skips
  /// straight through. The server decides.
  Future<void> _checkExistingSession() async {
    final ok = await ref.read(adminOtpServiceProvider).isSessionVerified();
    if (ok && mounted) _markVerified();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _codeController.dispose();
    super.dispose();
  }

  void _startResendTimer([Duration duration = AdminOtpService.resendAfter]) {
    _timer?.cancel();
    final milliseconds = duration.inMilliseconds;
    final seconds = milliseconds <= 0 ? 0 : (milliseconds + 999) ~/ 1000;
    setState(() {
      _resendIn = seconds;
      _cooldownTotalSeconds = seconds;
      if (seconds == 0) _showCooldownNotice = false;
    });
    if (seconds == 0) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() {
        _resendIn = (_resendIn - 1).clamp(0, _cooldownTotalSeconds);
        if (_resendIn == 0) _showCooldownNotice = false;
      });
      if (_resendIn == 0) t.cancel();
    });
  }

  Future<void> _send() async {
    final user = ref.read(authStateProvider).value;
    if (user == null || _busy || _resendIn > 0) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await ref
          .read(adminOtpServiceProvider)
          .requestCode(user, _channel);
      if (!mounted) return;
      _codeController.clear();
      setState(() {
        _sent = result;
        _showCooldownNotice = false;
      });
      _startResendTimer();
    } on OtpCooldownException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = null;
        _showCooldownNotice = true;
      });
      _startResendTimer(e.retryAfter);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _showCooldownNotice = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify() async {
    final code = _codeController.text.trim();
    if (code.length != AdminOtpService.codeLength) {
      setState(() => _error = 'Enter the 6-digit code.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final ok = await ref.read(adminOtpServiceProvider).verify(code);
      if (!mounted) return;
      if (ok) {
        _markVerified();
      } else {
        HapticFeedback.heavyImpact();
        _codeController.clear();
        setState(() => _error = 'Incorrect code. Please try again.');
      }
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _markVerified() {
    ref.read(adminOtpVerifiedProvider.notifier).state = true;
    if (mounted) context.go('/admin');
  }

  Future<void> _cancel() async {
    await ref.read(authStateProvider.notifier).logout();
    if (mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = ref.watch(authStateProvider).value;
    if (user == null) return const Scaffold(body: LoadingView());

    final sms = AdminOtpService.destinationFor(user, OtpChannel.sms);
    final email = AdminOtpService.destinationFor(user, OtpChannel.email);

    return AuthLayout(
      title: 'Verify it’s you',
      subtitle: 'Administrator accounts need a one-time code to sign in.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_showCooldownNotice && _resendIn > 0) ...[
            _CooldownNotice(
              secondsRemaining: _resendIn,
              totalSeconds: _cooldownTotalSeconds,
            ),
            const SizedBox(height: 16),
          ],
          if (_error != null) ...[
            AlertStrip(
              message: _error!,
              icon: Icons.error_outline_rounded,
              color: AppColors.error,
              bgColor: AppColors.errorLight,
            ),
            const SizedBox(height: 16),
          ],
          if (_sent == null) ...[
            Text('Send the code by', style: theme.textTheme.labelLarge),
            const SizedBox(height: 8),
            _ChannelOption(
              icon: Icons.sms_outlined,
              title: 'Text message (SMS)',
              detail: sms == null
                  ? 'No mobile number on this account'
                  : AdminOtpService.maskPhone(sms),
              selected: _channel == OtpChannel.sms,
              enabled: sms != null,
              onTap: () => setState(() => _channel = OtpChannel.sms),
            ),
            const SizedBox(height: 8),
            _ChannelOption(
              icon: Icons.email_outlined,
              title: 'Email',
              detail: email == null
                  ? 'No email address on this account'
                  : AdminOtpService.maskEmail(email),
              selected: _channel == OtpChannel.email,
              enabled: email != null,
              onTap: () => setState(() => _channel = OtpChannel.email),
            ),
            const SizedBox(height: 20),
            PrimaryButton(
              label: _resendIn > 0
                  ? 'Send code in ${_formatOtpCountdown(_resendIn)}'
                  : 'Send code',
              isLoading: _busy,
              onPressed: (sms ?? email) == null || _resendIn > 0 ? null : _send,
            ),
          ] else ...[
            Text(
              'We sent a 6-digit code to ${_sent!.destination}. '
              'It expires in 5 minutes.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 20),
            TextField(
              key: const Key('otp-code-field'),
              controller: _codeController,
              autofocus: true,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              maxLength: AdminOtpService.codeLength,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w600,
                letterSpacing: 12,
              ),
              decoration: const InputDecoration(
                hintText: '••••••',
                counterText: '',
              ),
              onChanged: (v) {
                if (v.length == AdminOtpService.codeLength && !_busy) {
                  _verify();
                }
              },
            ),
            const SizedBox(height: 20),
            PrimaryButton(
              label: 'Verify',
              isLoading: _busy,
              onPressed: _verify,
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _resendIn > 0 || _busy ? null : _send,
              child: Text(
                _resendIn > 0
                    ? 'Resend code in ${_formatOtpCountdown(_resendIn)}'
                    : 'Resend code',
              ),
            ),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => setState(() {
                      _sent = null;
                      _error = null;
                    }),
              child: const Text('Use a different method'),
            ),
          ],
          const SizedBox(height: 8),
          TextButton(
            onPressed: _busy ? null : _cancel,
            child: const Text('Cancel and sign out'),
          ),
        ],
      ),
    );
  }
}

String _formatOtpCountdown(int seconds) {
  final minutes = seconds ~/ 60;
  final remainingSeconds = seconds % 60;
  return '${minutes.toString().padLeft(2, '0')}:'
      '${remainingSeconds.toString().padLeft(2, '0')}';
}

class _CooldownNotice extends StatelessWidget {
  const _CooldownNotice({
    required this.secondsRemaining,
    required this.totalSeconds,
  });

  final int secondsRemaining;
  final int totalSeconds;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final countdown = _formatOtpCountdown(secondsRemaining);

    return Semantics(
      container: true,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: colors.primaryContainer,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: colors.primary.withValues(alpha: 0.25)),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 56,
              height: 56,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CircularProgressIndicator(
                    value: (secondsRemaining / totalSeconds).clamp(0.0, 1.0),
                    strokeWidth: 3,
                    color: colors.primary,
                    backgroundColor: colors.primary.withValues(alpha: 0.15),
                    semanticsLabel: 'Time until another code can be requested',
                    semanticsValue:
                        '${(secondsRemaining / totalSeconds * 100).round()}',
                  ),
                  Semantics(
                    label: '$secondsRemaining seconds remaining',
                    child: ExcludeSemantics(
                      child: Text(
                        countdown,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onPrimaryContainer,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Your next code is almost ready',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: colors.onPrimaryContainer,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'For your security, wait for the countdown to finish '
                    'before requesting another code.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onPrimaryContainer,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChannelOption extends StatelessWidget {
  const _ChannelOption({
    required this.icon,
    required this.title,
    required this.detail,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String detail;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Material(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          onTap: enabled ? onTap : null,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(
                color: selected && enabled
                    ? scheme.primary
                    : Colors.transparent,
                width: 1.5,
              ),
            ),
            child: Row(
              children: [
                Icon(icon, color: scheme.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        detail,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Icon(
                  selected && enabled
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  color: selected && enabled
                      ? scheme.primary
                      : scheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
