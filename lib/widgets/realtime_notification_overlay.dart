import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config/app_theme.dart';
import '../config/constants.dart';
import '../models/models.dart';
import '../services/notification_service.dart';

/// Interactive top-level overlay that listens to [NotificationService.pushStream]
/// and real-time connectivity changes, rendering:
/// 1. Real-time push notification banners across all screens.
/// 2. Modern online/offline status notifications informing all views of connection state.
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

  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  bool _isOnline = true;
  bool _showOnlineRestoredBanner = false;
  bool _collapsedOfflinePill = false;
  Timer? _onlineRestoredTimer;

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
    _initConnectivity();
  }

  Future<void> _initConnectivity() async {
    try {
      final results = await Connectivity().checkConnectivity();
      final online = !results.contains(ConnectivityResult.none);
      if (mounted) {
        setState(() {
          _isOnline = online;
        });
      }
    } catch (_) {}

    _connectivitySub = Connectivity().onConnectivityChanged.listen((results) {
      final online = !results.contains(ConnectivityResult.none);
      if (!mounted) return;

      if (_isOnline && !online) {
        // Transitioned to offline
        setState(() {
          _isOnline = false;
          _collapsedOfflinePill = false;
          _showOnlineRestoredBanner = false;
        });
        try {
          HapticFeedback.mediumImpact();
        } catch (_) {}
      } else if (!_isOnline && online) {
        // Transitioned to online
        setState(() {
          _isOnline = true;
          _showOnlineRestoredBanner = true;
          _collapsedOfflinePill = false;
        });
        try {
          HapticFeedback.lightImpact();
        } catch (_) {}
        _onlineRestoredTimer?.cancel();
        _onlineRestoredTimer = Timer(const Duration(seconds: 4), () {
          if (mounted) {
            setState(() {
              _showOnlineRestoredBanner = false;
            });
          }
        });
      }
    });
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
    _connectivitySub?.cancel();
    _onlineRestoredTimer?.cancel();
    _dismissTimer?.cancel();
    _progressTimer?.cancel();
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final notif = _currentNotification;
    final showConnectivityHeader = !_isOnline || _showOnlineRestoredBanner;

    return Stack(
      children: [
        widget.child,

              // Connectivity Status Banner / Pill at top of all views
              if (showConnectivityHeader)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 540),
                          child: ConnectivityBannerCard(
                            isOnline: _isOnline,
                            isCollapsed: _collapsedOfflinePill,
                            onToggleCollapse: () {
                              setState(() {
                                _collapsedOfflinePill = !_collapsedOfflinePill;
                              });
                            },
                            onDismissOnlineBanner: () {
                              setState(() {
                                _showOnlineRestoredBanner = false;
                              });
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

              // Realtime Push Notification heads-up banner
              if (notif != null)
                Positioned(
                  top: (showConnectivityHeader && !_collapsedOfflinePill) ? 68 : 0,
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
                              'PACKET CARE • ${_typeLabel()}',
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
                  Tooltip(
                    message: 'Dismiss notification',
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: onClose,
                        child: Container(
                          width: 28,
                          height: 28,
                          alignment: Alignment.center,
                          child: Icon(
                            Icons.close,
                            size: 18,
                            color: isDark ? Colors.white60 : Colors.black45,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Progress bar indicator
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(18),
              ),
              child: LinearProgressIndicator(
                value: dismissProgress,
                minHeight: 2.5,
                backgroundColor: isDark
                    ? Colors.white10
                    : Colors.black.withValues(alpha: 0.05),
                valueColor: AlwaysStoppedAnimation<Color>(accent),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ConnectivityBannerCard extends StatelessWidget {
  const ConnectivityBannerCard({
    super.key,
    required this.isOnline,
    required this.isCollapsed,
    required this.onToggleCollapse,
    required this.onDismissOnlineBanner,
  });

  final bool isOnline;
  final bool isCollapsed;
  final VoidCallback onToggleCollapse;
  final VoidCallback onDismissOnlineBanner;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    if (isOnline) {
      // Reconnected Online Toast Banner
      return Material(
        color: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF064E3B) : const Color(0xFFECFDF5),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppColors.success.withValues(alpha: 0.35),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.10),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: const BoxDecoration(
                  color: AppColors.success,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.wifi_rounded,
                  size: 14,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'ONLINE MODE · CONNECTED',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                        color: isDark ? Colors.white : AppColors.success,
                      ),
                    ),
                    Text(
                      'Connected to Barangay Puyat Health Center. All records synced.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color:
                            isDark ? Colors.white70 : const Color(0xFF065F46),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: onDismissOnlineBanner,
                  child: Container(
                    width: 24,
                    height: 24,
                    alignment: Alignment.center,
                    child: Icon(
                      Icons.close,
                      size: 16,
                      color: isDark ? Colors.white70 : AppColors.success,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Offline Mode Card (Collapsed vs Expanded)
    if (isCollapsed) {
      return Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onToggleCollapse,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF78350F)
                  : const Color(0xFFFEF3C7),
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(
                color: AppColors.warning.withValues(alpha: 0.4),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.wifi_off_rounded,
                  size: 14,
                  color: Color(0xFFB45309),
                ),
                SizedBox(width: 6),
                Text(
                  'Offline Mode · Barangay Puyat',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF92400E),
                  ),
                ),
                SizedBox(width: 4),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 16,
                  color: Color(0xFFB45309),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF451A03) : const Color(0xFFFFFBEB),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: const Color(0xFFF59E0B).withValues(alpha: 0.35),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B).withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.wifi_off_rounded,
                size: 16,
                color: Color(0xFFD97706),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Text(
                        'OFFLINE MODE · OPERATING LOCALLY',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                          color: isDark
                              ? const Color(0xFFFDE68A)
                              : const Color(0xFFB45309),
                        ),
                      ),
                      const Spacer(),
                      InkWell(
                        onTap: onToggleCollapse,
                        child: Text(
                          'Minimize',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? Colors.white70
                                : const Color(0xFF92400E),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'App is fully operational offline. All changes are stored locally and will automatically sync with Barangay Puyat Health Center once reconnected.',
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.3,
                      color: isDark
                          ? const Color(0xFFFEF3C7)
                          : const Color(0xFF78350F),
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
