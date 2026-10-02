import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config/app_theme.dart';
import '../config/constants.dart';
import '../models/models.dart';
import '../services/notification_service.dart';

/// Interactive top-level overlay that listens to [NotificationService.pushStream]
/// and renders a floating, heads-up in-app real-time push banner with tactile
/// haptics, animated slide-in, auto-dismiss, and tap navigation.
class RealtimeNotificationOverlay extends StatefulWidget {
  const RealtimeNotificationOverlay({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  State<RealtimeNotificationOverlay> createState() =>
      _RealtimeNotificationOverlayState();
}

class _RealtimeNotificationOverlayState
    extends State<RealtimeNotificationOverlay>
    with SingleTickerProviderStateMixin {
  StreamSubscription<AppNotification>? _subscription;
  AppNotification? _currentNotification;

  late final AnimationController _animController;
  late final Animation<Offset> _slideAnimation;
  late final Animation<double> _fadeAnimation;

  Timer? _dismissTimer;
  Timer? _progressTimer;
  double _dismissProgress = 1.0;
  static const int _displayDurationMs = 4500;
  static const int _progressTickMs = 50;

  @override
  void initState() {
    super.initState();

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, -1.2),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _animController,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      ),
    );

    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(
      CurvedAnimation(
        parent: _animController,
        curve: Curves.easeOut,
      ),
    );

    _subscription = NotificationService.pushStream.listen(_showNotification);
  }

  void _showNotification(AppNotification notif) {
    if (!mounted) return;

    _dismissTimer?.cancel();
    _progressTimer?.cancel();

    setState(() {
      _currentNotification = notif;
      _dismissProgress = 1.0;
    });

    _animController.forward(from: 0.0);

    // Track smooth progress for the card progress bar
    final totalTicks = _displayDurationMs ~/ _progressTickMs;
    var currentTick = 0;

    _progressTimer = Timer.periodic(
      const Duration(milliseconds: _progressTickMs),
      (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }
        currentTick++;
        setState(() {
          _dismissProgress = (1.0 - (currentTick / totalTicks)).clamp(0.0, 1.0);
        });
        if (currentTick >= totalTicks) {
          timer.cancel();
        }
      },
    );

    // Auto dismiss after duration
    _dismissTimer = Timer(const Duration(milliseconds: _displayDurationMs), () {
      _dismissBanner();
    });
  }

  void _dismissBanner() {
    if (!mounted) return;
    _dismissTimer?.cancel();
    _progressTimer?.cancel();

    _animController.reverse().then((_) {
      if (mounted) {
        setState(() {
          _currentNotification = null;
        });
      }
    });
  }

  void _handleBannerTap() {
    final notif = _currentNotification;
    _dismissBanner();

    if (notif != null) {
      try {
        HapticFeedback.lightImpact();
      } catch (_) {}

      if (NotificationService.onNotificationTap != null) {
        NotificationService.onNotificationTap!(notif);
      }
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _dismissTimer?.cancel();
    _progressTimer?.cancel();
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final notif = _currentNotification;

    return Stack(
      children: [
        widget.child,
        if (notif != null)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: SlideTransition(
                      position: _slideAnimation,
                      child: FadeTransition(
                        opacity: _fadeAnimation,
                        child: GestureDetector(
                          onVerticalDragUpdate: (details) {
                            if (details.primaryDelta != null &&
                                details.primaryDelta! < -4) {
                              _dismissBanner();
                            }
                          },
                          onTap: _handleBannerTap,
                          child: _NotificationBannerCard(
                            notification: notif,
                            dismissProgress: _dismissProgress,
                            onClose: _dismissBanner,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _NotificationBannerCard extends StatelessWidget {
  const _NotificationBannerCard({
    required this.notification,
    required this.dismissProgress,
    required this.onClose,
  });

  final AppNotification notification;
  final double dismissProgress;
  final VoidCallback onClose;

  Color _accentColor() {
    switch (notification.type) {
      case NotificationType.due:
        return AppColors.warning;
      case NotificationType.overdue:
        return AppColors.error;
      case NotificationType.update:
        return AppColors.success;
      case NotificationType.system:
        return AppColors.info;
      case NotificationType.reminder:
        return AppColors.primary;
    }
  }

  IconData _iconData() {
    switch (notification.type) {
      case NotificationType.due:
        return Icons.alarm_on_rounded;
      case NotificationType.overdue:
        return Icons.warning_amber_rounded;
      case NotificationType.update:
        return Icons.check_circle_rounded;
      case NotificationType.system:
        return Icons.verified_user_outlined;
      case NotificationType.reminder:
        return Icons.notifications_active_rounded;
    }
  }

  String _typeLabel() {
    switch (notification.type) {
      case NotificationType.due:
        return 'DOSE DUE';
      case NotificationType.overdue:
        return 'OVERDUE ALERT';
      case NotificationType.update:
        return 'HEALTH RECORD';
      case NotificationType.system:
        return 'SYSTEM NOTICE';
      case NotificationType.reminder:
        return 'REMINDER';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = _accentColor();

    return Material(
      color: Colors.transparent,
      elevation: 0,
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.14)
                : accent.withValues(alpha: 0.28),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: (isDark ? Colors.black : const Color(0xFF0F172A))
                  .withValues(alpha: 0.16),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
            BoxShadow(
              color: accent.withValues(alpha: 0.10),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Leading type icon badge
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: isDark ? 0.22 : 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      _iconData(),
                      color: accent,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  // Notification texts
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Real-time live indicator eyebrow row
                        Row(
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: accent,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'PAKET CARE • ${_typeLabel()}',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.6,
                                color: accent,
                              ),
                            ),
                            const Spacer(),
                            const Text(
                              'Just now',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w500,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        // Title
                        Text(
                          notification.title,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                            color: isDark ? Colors.white : const Color(0xFF0F172A),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        // Message body
                        Text(
                          notification.message,
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.3,
                            color: isDark
                                ? const Color(0xFFCBD5E1)
                                : const Color(0xFF475569),
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Close button
                  IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 28,
                      minHeight: 28,
                    ),
                    splashRadius: 18,
                    color: isDark ? Colors.white54 : Colors.black45,
                    onPressed: onClose,
                    tooltip: 'Dismiss notification',
                  ),
                ],
              ),
            ),
            // Progress bar indicator
            Container(
              height: 2.5,
              width: double.infinity,
              color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: dismissProgress,
                child: Container(
                  color: accent,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
