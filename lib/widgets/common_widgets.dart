import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_theme.dart';
import '../config/constants.dart';
import '../data/locations/location_data.dart';
import '../models/models.dart';
import '../providers/providers.dart';
export 'app_logo.dart';

class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status, this.compact = false});

  final VaccineStatus status;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final (color, lightBg) = _colors();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? color.withValues(alpha: 0.16) : lightBg;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          fontSize: compact ? 11 : 12,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  (Color, Color) _colors() {
    switch (status) {
      case VaccineStatus.completed:
        return (AppColors.success, AppColors.successLight);
      case VaccineStatus.due:
        return (AppColors.warning, AppColors.warningLight);
      case VaccineStatus.overdue:
        return (AppColors.error, AppColors.errorLight);
      case VaccineStatus.upcoming:
        return (AppColors.info, AppColors.infoLight);
    }
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.action,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? subtitle;
  final Widget? action;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.pageHorizontal,
        24,
        AppSpacing.pageHorizontal,
        10,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 5,
            height: 22,
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          ?action,
          if (actionLabel != null && onAction != null)
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
        ],
      ),
    );
  }
}

class AppDivider extends StatelessWidget {
  const AppDivider({super.key, this.indent = AppSpacing.pageHorizontal});

  final double indent;

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      indent: indent,
      endIndent: indent,
      color: Theme.of(context).colorScheme.outlineVariant,
    );
  }
}

class ListRow extends StatelessWidget {
  const ListRow({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.leading,
    this.onTap,
    this.showDivider = true,
    this.showAvatar = false,
    this.dense = false,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget? leading;
  final VoidCallback? onTap;
  final bool showDivider;
  final bool showAvatar;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    Widget? effectiveLeading = leading;
    if (showAvatar && leading == null) {
      effectiveLeading = AvatarInitials(name: title, size: dense ? 38 : 44);
    }

    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Container(
          margin: const EdgeInsets.symmetric(
            horizontal: AppSpacing.pageHorizontal,
          ),
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: scheme.outlineVariant, width: 1),
            boxShadow: [
              BoxShadow(
                color: scheme.primary.withValues(alpha: 0.04),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: dense ? 10 : 14,
                ),
                child: Row(
                  children: [
                    if (effectiveLeading != null) ...[
                      effectiveLeading,
                      const SizedBox(width: 14),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          if (subtitle != null) ...[
                            const SizedBox(height: 3),
                            Text(
                              subtitle!,
                              style: Theme.of(context).textTheme.bodySmall,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (trailing != null) ...[
                      const SizedBox(width: 8),
                      trailing!,
                    ],
                    if (onTap != null)
                      const Padding(
                        padding: EdgeInsets.only(left: 4),
                        child: Icon(Icons.chevron_right, size: 20),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (showDivider) const SizedBox(height: 8),
      ],
    );
  }
}

class AvatarInitials extends StatelessWidget {
  const AvatarInitials({
    super.key,
    required this.name,
    this.size = 44,
    this.color,
  });

  final String name;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final initials = name
        .trim()
        .split(' ')
        .take(2)
        .map((w) => w.isNotEmpty ? w[0].toUpperCase() : '')
        .join();
    final bg = color ?? AppColors.primary;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg.withValues(alpha: 0.1),
        shape: BoxShape.circle,
        border: Border.all(color: bg.withValues(alpha: 0.25)),
      ),
      alignment: Alignment.center,
      child: Text(
        initials,
        style: TextStyle(
          color: bg,
          fontWeight: FontWeight.w700,
          fontSize: size * 0.35,
        ),
      ),
    );
  }
}

class StatRow extends StatelessWidget {
  const StatRow({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
    this.icon,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.pageHorizontal,
        vertical: 12,
      ),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18, color: valueColor ?? scheme.onSurfaceVariant),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
          ),
          Text(
            value,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: valueColor ?? scheme.onSurface,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class CompactCounter extends StatelessWidget {
  const CompactCounter({
    super.key,
    required this.label,
    required this.count,
    this.color,
    this.expand = false,
  });

  final String label;
  final int count;
  final Color? color;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$count',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            color: color ?? AppColors.primary,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
      ],
    );

    if (expand) {
      return Expanded(child: content);
    }
    return content;
  }
}

class ProgressBar extends StatelessWidget {
  const ProgressBar({
    super.key,
    required this.progress,
    this.height = 8,
    this.color,
  });

  final double progress;
  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: LinearProgressIndicator(
        value: progress.clamp(0, 100) / 100,
        minHeight: height,
        backgroundColor: scheme.outlineVariant,
        color: color ?? scheme.primary,
        borderRadius: BorderRadius.circular(height / 2),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    this.title,
    required this.message,
    this.icon = Icons.inbox_outlined,
    this.actionLabel,
    this.onAction,
    this.actionWidget,
  });

  final String? title;
  final String message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Widget? actionWidget;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: title != null ? '$title: $message' : message,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 48),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.10),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.20),
                    width: 1.5,
                  ),
                ),
                child: Icon(icon, size: 44, color: AppColors.primary),
              ),
              const SizedBox(height: 20),
              if (title != null) ...[
                Text(
                  title!,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
              ],
              Text(
                message,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.45,
                ),
                textAlign: TextAlign.center,
              ),
              if (actionWidget != null) ...[
                const SizedBox(height: 20),
                actionWidget!,
              ] else if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 22),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                  ),
                  icon: const Icon(Icons.add_circle_outline, size: 18),
                  label: Text(
                    actionLabel!,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  onPressed: onAction,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class LoadingView extends StatelessWidget {
  const LoadingView({super.key, this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 36,
            height: 36,
            child: CircularProgressIndicator(
              color: AppColors.primary,
              strokeWidth: 3,
            ),
          ),
          if (message != null) ...[
            const SizedBox(height: 16),
            Text(message!, style: Theme.of(context).textTheme.bodySmall),
          ],
        ],
      ),
    );
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView({
    super.key,
    required this.message,
    this.title = 'Unable to Load Data',
    this.onRetry,
  });

  final String message;
  final String title;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isNetwork =
        message.contains('Exception') ||
        message.contains('SocketException') ||
        message.contains('Failed host lookup');

    return Semantics(
      label: '$title. $message',
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(36),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.error.withValues(alpha: 0.3),
                    width: 1.5,
                  ),
                ),
                child: Icon(
                  isNetwork
                      ? Icons.wifi_off_rounded
                      : Icons.error_outline_rounded,
                  size: 38,
                  color: AppColors.error,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                title,
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                isNetwork
                    ? 'Connection to Barangay Puyat Health Hub is unavailable. Please check your network and retry.'
                    : message,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.4,
                ),
                textAlign: TextAlign.center,
              ),
              if (onRetry != null) ...[
                const SizedBox(height: 22),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                  ),
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text(
                    'Retry Connection',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  onPressed: onRetry,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.icon,
    this.height = 52,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final IconData? icon;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: SizedBox(
        width: double.infinity,
        height: height,
        child: ElevatedButton(
          onPressed: isLoading ? null : onPressed,
          child: isLoading
              ? const SizedBox(
                  height: 22,
                  width: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: Colors.white,
                  ),
                )
              : (icon != null
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(icon, size: 20),
                          const SizedBox(width: 8),
                          Text(label),
                        ],
                      )
                    : Text(label)),
        ),
      ),
    );
  }
}

class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.icon,
    this.height = 52,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final IconData? icon;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: label,
      child: SizedBox(
        width: double.infinity,
        height: height,
        child: OutlinedButton(
          onPressed: isLoading ? null : onPressed,
          style: OutlinedButton.styleFrom(
            side: BorderSide(color: scheme.outlineVariant, width: 1.5),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
          ),
          child: isLoading
              ? SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: scheme.primary,
                  ),
                )
              : (icon != null
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(icon, size: 18),
                          const SizedBox(width: 8),
                          Text(label),
                        ],
                      )
                    : Text(label)),
        ),
      ),
    );
  }
}

class DestructiveButton extends StatelessWidget {
  const DestructiveButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.icon = Icons.delete_outline_rounded,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: SizedBox(
        width: double.infinity,
        height: 50,
        child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.error,
            side: BorderSide(color: AppColors.error.withValues(alpha: 0.5)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
          ),
          icon: isLoading
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.error,
                  ),
                )
              : Icon(icon, size: 18),
          label: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          onPressed: isLoading ? null : onPressed,
        ),
      ),
    );
  }
}

class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.label,
    this.controller,
    this.hint,
    this.obscureText = false,
    this.keyboardType,
    this.validator,
    this.maxLines = 1,
    this.readOnly = false,
    this.onTap,
    this.suffix,
    this.prefixIcon,
    this.isRequired = false,
    this.helperText,
    this.onChanged,
    this.showClearButton = false,
  });

  final String label;
  final TextEditingController? controller;
  final String? hint;
  final bool obscureText;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;
  final int maxLines;
  final bool readOnly;
  final VoidCallback? onTap;
  final Widget? suffix;
  final IconData? prefixIcon;
  final bool isRequired;
  final String? helperText;
  final ValueChanged<String>? onChanged;
  final bool showClearButton;

  @override
  Widget build(BuildContext context) {
    Widget? effectiveSuffix = suffix;
    if (showClearButton && controller != null && !readOnly) {
      effectiveSuffix = ListenableBuilder(
        listenable: controller!,
        builder: (context, _) {
          if (controller!.text.isEmpty) {
            return suffix ?? const SizedBox.shrink();
          }
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.clear, size: 18),
                tooltip: 'Clear input',
                onPressed: () {
                  controller!.clear();
                  onChanged?.call('');
                },
              ),
              ?suffix,
            ],
          );
        },
      );
    }

    return Semantics(
      label: '$label${isRequired ? " required" : ""}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                label.toUpperCase(),
                style: Theme.of(context).textTheme.labelLarge,
              ),
              if (isRequired) ...[
                const SizedBox(width: 4),
                const Text(
                  '*',
                  style: TextStyle(
                    color: AppColors.error,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: controller,
            obscureText: obscureText,
            keyboardType: keyboardType,
            validator: validator,
            maxLines: maxLines,
            readOnly: readOnly,
            onTap: onTap,
            onChanged: onChanged,
            textInputAction: maxLines == 1
                ? TextInputAction.next
                : TextInputAction.newline,
            enableSuggestions: !obscureText,
            autocorrect: !obscureText,
            decoration: InputDecoration(
              hintText: hint,
              helperText: helperText,
              suffixIcon: effectiveSuffix,
              prefixIcon: prefixIcon != null
                  ? Icon(
                      prefixIcon,
                      size: 20,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    )
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}

class TimelineItem extends StatelessWidget {
  const TimelineItem({
    super.key,
    required this.title,
    required this.subtitle,
    required this.status,
    required this.isFirst,
    required this.isLast,
    this.dateGiven,
    this.onTap,
  });

  final String title;
  final String subtitle;
  final VaccineStatus status;
  final bool isFirst;
  final bool isLast;
  final String? dateGiven;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 56,
                child: Column(
                  children: [
                    if (!isFirst)
                      Expanded(
                        child: Container(
                          width: 2,
                          color: scheme.outlineVariant,
                        ),
                      ),
                    _dot(),
                    if (!isLast)
                      Expanded(
                        child: Container(
                          width: 2,
                          color: scheme.outlineVariant,
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: Container(
                  margin: EdgeInsets.fromLTRB(
                    0,
                    isFirst ? 0 : 4,
                    AppSpacing.pageHorizontal,
                    isLast ? 8 : 12,
                  ),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    border: Border.all(color: scheme.outlineVariant),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          StatusChip(status: status, compact: true),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        subtitle,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      if (dateGiven != null) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(
                              Icons.check_circle_outline,
                              size: 14,
                              color: AppColors.success,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Given: $dateGiven',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: AppColors.success),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dot() {
    Color color;
    switch (status) {
      case VaccineStatus.completed:
        color = AppColors.success;
      case VaccineStatus.due:
        color = AppColors.warning;
      case VaccineStatus.overdue:
        color = AppColors.error;
      case VaccineStatus.upcoming:
        color = AppColors.info;
    }
    return Container(
      width: 16,
      height: 16,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.4),
            blurRadius: 6,
            spreadRadius: 1,
          ),
        ],
      ),
    );
  }
}

class QuickActionRow extends StatelessWidget {
  const QuickActionRow({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.subtitle,
    this.color,
  });

  final IconData icon;
  final String label;
  final String? subtitle;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppColors.primary;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: c.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: c, size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 1),
                      Text(
                        subtitle!,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right,
                color: Theme.of(
                  context,
                ).colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
                size: 19,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ThemeModeSelector extends ConsumerWidget {
  const ThemeModeSelector({super.key, this.showTitle = false});

  final bool showTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: showTitle ? AppSpacing.pageHorizontal : 0,
        vertical: 4,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showTitle) ...[
            Text(
              'Appearance',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
          ],
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<ThemeMode>(
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                padding: const EdgeInsets.symmetric(vertical: 10),
              ),
              segments: const [
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.system,
                  icon: Icon(Icons.smartphone_outlined, size: 18),
                  label: Text('System'),
                ),
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.light,
                  icon: Icon(Icons.light_mode_outlined, size: 18),
                  label: Text('Light'),
                ),
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.dark,
                  icon: Icon(Icons.dark_mode_outlined, size: 18),
                  label: Text('Dark'),
                ),
              ],
              selected: {mode},
              onSelectionChanged: (selection) {
                if (selection.isNotEmpty) {
                  ref
                      .read(themeModeProvider.notifier)
                      .setThemeMode(selection.first);
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}

class InfoTile extends StatelessWidget {
  const InfoTile({
    super.key,
    required this.label,
    required this.value,
    this.icon,
  });

  final String label;
  final String value;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18, color: scheme.onSurfaceVariant),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label.toUpperCase(),
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: 4),
                Text(value, style: Theme.of(context).textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Interactive Purok selector supporting manual text input, dynamic addition,
/// and deduction (removal) of Purok units within a Barangay health station.
class PurokManualInputSelector extends ConsumerStatefulWidget {
  const PurokManualInputSelector({
    super.key,
    required this.barangayId,
    required this.selectedPurokId,
    this.selectedPurokName,
    required this.onChanged,
    this.labelText = 'Purok / Zone',
    this.allowDeduct = true,
  });

  final String? barangayId;
  final String? selectedPurokId;
  final String? selectedPurokName;
  final void Function(String? purokId, String? purokName) onChanged;
  final String labelText;
  final bool allowDeduct;

  @override
  ConsumerState<PurokManualInputSelector> createState() =>
      _PurokManualInputSelectorState();
}

class _PurokManualInputSelectorState
    extends ConsumerState<PurokManualInputSelector> {
  final _manualController = TextEditingController();
  bool _isManualAdding = false;

  @override
  void dispose() {
    _manualController.dispose();
    super.dispose();
  }

  void _handleAddPurok() {
    // Puroks are fixed to 7 for Barangay Puyat.
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Puroks are fixed to 7 official puroks for Barangay Puyat.',
        ),
        duration: Duration(seconds: 2),
      ),
    );
    setState(() => _isManualAdding = false);
  }

  void _handleDeductPurok(Purok purok) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cannot Remove Purok'),
        content: const Text(
          'Puroks are fixed to 7 official puroks for Barangay Puyat and cannot be removed.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    if (widget.barangayId == null || widget.barangayId!.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isDark
              ? theme.colorScheme.surfaceContainerHigh
              : theme.colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
        child: Row(
          children: [
            Icon(
              Icons.info_outline_rounded,
              size: 18,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Select a Barangay Health Station above to choose or enter a Purok.',
                style: TextStyle(
                  fontSize: 12,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final purokList = LocationData.puroksForBarangay(widget.barangayId!);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header Row
        Row(
          children: [
            Text(
              widget.labelText,
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Text(
                '${purokList.length} registered',
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ),
            const Spacer(),
            TextButton.icon(
              onPressed: () =>
                  setState(() => _isManualAdding = !_isManualAdding),
              icon: Icon(
                _isManualAdding
                    ? Icons.close_rounded
                    : Icons.add_circle_outline_rounded,
                size: 16,
              ),
              label: Text(
                _isManualAdding ? 'Close Input' : 'Add / Manual Input',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),

        // Available Purok Chips
        if (purokList.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'No puroks listed for this barangay. Use manual input below to add one.',
              style: TextStyle(
                fontSize: 12,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: purokList.map((p) {
              final isSelected =
                  widget.selectedPurokId == p.id ||
                  (widget.selectedPurokName != null &&
                      widget.selectedPurokName!.toLowerCase() ==
                          p.name.toLowerCase());

              return Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    if (isSelected) {
                      widget.onChanged(null, null);
                    } else {
                      widget.onChanged(p.id, p.name);
                    }
                  },
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: EdgeInsets.fromLTRB(
                      12,
                      6,
                      widget.allowDeduct ? 6 : 12,
                      6,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.primary
                          : (isDark
                                ? theme.colorScheme.surfaceContainerHigh
                                : Colors.white),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      border: Border.all(
                        color: isSelected
                            ? AppColors.primary
                            : theme.colorScheme.outlineVariant,
                        width: isSelected ? 1.5 : 1,
                      ),
                      boxShadow: [
                        if (isSelected && !isDark)
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.2),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isSelected) ...[
                          const Icon(
                            Icons.check_rounded,
                            size: 14,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 4),
                        ],
                        Text(
                          p.name,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: isSelected
                                ? FontWeight.w800
                                : FontWeight.w600,
                            color: isSelected
                                ? Colors.white
                                : theme.colorScheme.onSurface,
                          ),
                        ),
                        if (widget.allowDeduct) ...[
                          const SizedBox(width: 4),
                          InkWell(
                            onTap: () => _handleDeductPurok(p),
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                            child: Padding(
                              padding: const EdgeInsets.all(2),
                              child: Icon(
                                Icons.remove_circle_outline_rounded,
                                size: 14,
                                color: isSelected
                                    ? Colors.white.withValues(alpha: 0.8)
                                    : AppColors.error,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),

        // Manual Input / Add Expandable Section
        if (_isManualAdding) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark
                  ? theme.colorScheme.surfaceContainerHigh
                  : AppColors.primaryLight,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.3),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Manual Purok Input & Registration',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _manualController,
                        decoration: InputDecoration(
                          hintText: 'e.g. Purok 5, Sitio Riverside...',
                          isDense: true,
                          filled: true,
                          fillColor: isDark
                              ? theme.colorScheme.surface
                              : Colors.white,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            borderSide: BorderSide(
                              color: theme.colorScheme.outlineVariant,
                            ),
                          ),
                        ),
                        onSubmitted: (_) => _handleAddPurok(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      onPressed: _handleAddPurok,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        minimumSize: const Size(0, 42),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.md),
                        ),
                      ),
                      icon: const Icon(Icons.add_rounded, size: 16),
                      label: const Text(
                        'Add',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Type a new or custom Purok name and tap Add to register and select it.',
                  style: TextStyle(
                    fontSize: 11,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

// =============================================================================
// ADVANCED FORM & INPUT COMPONENTS
// =============================================================================

/// Official 7 Puroks of Barangay Puyat, Carmen, Surigao del Sur
class PuyatPuroks {
  static const List<({String id, String name})> list = [
    (id: 'purok-brgy-mun-carmen-puyat-1', name: 'Purok 1'),
    (id: 'purok-brgy-mun-carmen-puyat-2', name: 'Purok 2'),
    (id: 'purok-brgy-mun-carmen-puyat-3', name: 'Purok 3'),
    (id: 'purok-brgy-mun-carmen-puyat-4', name: 'Purok 4'),
    (id: 'purok-brgy-mun-carmen-puyat-5', name: 'Purok 5'),
    (id: 'purok-brgy-mun-carmen-puyat-6', name: 'Purok 6'),
    (id: 'purok-brgy-mun-carmen-puyat-7', name: 'Purok 7'),
  ];
}

/// Dedicated dropdown for Barangay Puyat's official 7 Puroks without manual add/deduct
class PurokDropdownField extends StatelessWidget {
  const PurokDropdownField({
    super.key,
    required this.selectedPurokId,
    this.selectedPurokName,
    required this.onChanged,
    this.labelText = 'Purok (Barangay Puyat)',
    this.isRequired = true,
  });

  final String? selectedPurokId;
  final String? selectedPurokName;
  final void Function(String? purokId, String? purokName) onChanged;
  final String labelText;
  final bool isRequired;

  @override
  Widget build(BuildContext context) {
    // Find match by id or name
    final matched = PuyatPuroks.list
        .where(
          (p) =>
              p.id == selectedPurokId ||
              (selectedPurokName != null &&
                  p.name.toLowerCase() == selectedPurokName!.toLowerCase()),
        )
        .firstOrNull;

    final effectiveValue = matched?.id;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              labelText.toUpperCase(),
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: const Text(
                '7 Official Puroks',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          decoration: InputDecoration(
            hintText: 'Select Purok (Purok 1 - 7)',
            prefixIcon: const Icon(Icons.location_on_outlined, size: 20),
            filled: true,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.lg),
            ),
          ),
          initialValue: effectiveValue,
          items: PuyatPuroks.list
              .map(
                (p) => DropdownMenuItem<String>(
                  value: p.id,
                  child: Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        margin: const EdgeInsets.only(right: 10),
                        decoration: const BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                      Text(
                        p.name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              )
              .toList(),
          onChanged: (id) {
            final found = PuyatPuroks.list.where((p) => p.id == id).firstOrNull;
            onChanged(found?.id, found?.name);
          },
          validator: isRequired
              ? (v) => v == null || v.isEmpty ? 'Please select a Purok' : null
              : null,
        ),
      ],
    );
  }
}

/// Separated name input fields: First Name, Middle Initial, Last Name, Suffix
class NameFieldsGroup extends StatelessWidget {
  const NameFieldsGroup({
    super.key,
    required this.firstNameController,
    required this.middleInitialController,
    required this.lastNameController,
    required this.suffixController,
    this.sectionTitle = 'Full Name Details',
    this.showLivePreview = true,
  });

  final TextEditingController firstNameController;
  final TextEditingController middleInitialController;
  final TextEditingController lastNameController;
  final TextEditingController suffixController;
  final String sectionTitle;
  final bool showLivePreview;

  /// Utility to format combined full name string
  static String formatFullName({
    required String first,
    String? middle,
    required String last,
    String? suffix,
  }) {
    final parts = <String>[];
    if (first.trim().isNotEmpty) parts.add(first.trim());
    if (middle != null && middle.trim().isNotEmpty) {
      final mi = middle.trim().replaceAll('.', '');
      parts.add('$mi.');
    }
    if (last.trim().isNotEmpty) parts.add(last.trim());
    if (suffix != null && suffix.trim().isNotEmpty) {
      parts.add(suffix.trim());
    }
    return parts.join(' ');
  }

  /// Utility to parse legacy or combined full name string into parts
  static ({String first, String middle, String last, String suffix})
  parseFullName(String fullName) {
    final raw = fullName.trim();
    if (raw.isEmpty) {
      return (first: '', middle: '', last: '', suffix: '');
    }

    final tokens = raw.split(RegExp(r'\s+'));
    final knownSuffixes = {'jr', 'jr.', 'sr', 'sr.', 'ii', 'iii', 'iv', 'v'};

    String suffix = '';
    if (tokens.length > 1 &&
        knownSuffixes.contains(tokens.last.toLowerCase())) {
      suffix = tokens.removeLast();
    }

    if (tokens.isEmpty) {
      return (first: '', middle: '', last: '', suffix: suffix);
    }
    if (tokens.length == 1) {
      return (first: tokens.first, middle: '', last: '', suffix: suffix);
    }
    if (tokens.length == 2) {
      return (first: tokens[0], middle: '', last: tokens[1], suffix: suffix);
    }

    // Look for a middle initial token (e.g. "P.", "P", "C.", "D")
    int miIdx = -1;
    for (int i = 1; i < tokens.length - 1; i++) {
      if (tokens[i].endsWith('.') ||
          (tokens[i].length == 1 && RegExp(r'[A-Za-z]').hasMatch(tokens[i]))) {
        miIdx = i;
        break;
      }
    }

    if (miIdx != -1) {
      final first = tokens.sublist(0, miIdx).join(' ');
      final middle = tokens[miIdx].replaceAll('.', '');
      final last = tokens.sublist(miIdx + 1).join(' ');
      return (first: first, middle: middle, last: last, suffix: suffix);
    }

    // If no explicit middle initial found, first token is first, last tokens are last
    if (tokens.length <= 2) {
      return (
        first: tokens.first,
        middle: '',
        last: tokens.length > 1 ? tokens.last : '',
        suffix: suffix,
      );
    }
    return (
      first: tokens.first,
      middle: '',
      last: tokens.sublist(1).join(' '),
      suffix: suffix,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 4,
              height: 14,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              sectionTitle.toUpperCase(),
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w800,
                color: AppColors.primary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Row 1: First Name (flex 2) & Middle Initial (flex 1)
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 2,
              child: AppTextField(
                label: 'First Name',
                controller: firstNameController,
                hint: 'e.g. Maria',
                prefixIcon: Icons.person_outline_rounded,
                validator: (v) => v == null || v.trim().isEmpty
                    ? 'First name required'
                    : null,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 1,
              child: AppTextField(
                label: 'M.I.',
                controller: middleInitialController,
                hint: 'e.g. S.',
                validator: (v) {
                  if (v != null && v.trim().length > 3) {
                    return 'Max 2 chars';
                  }
                  return null;
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Row 2: Last Name (flex 2) & Suffix (flex 1)
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 2,
              child: AppTextField(
                label: 'Last Name',
                controller: lastNameController,
                hint: 'e.g. Santos',
                prefixIcon: Icons.badge_outlined,
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Last name required' : null,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 1,
              child: AppTextField(
                label: 'Suffix',
                controller: suffixController,
                hint: 'Jr, III, none',
              ),
            ),
          ],
        ),

        if (showLivePreview) ...[
          const SizedBox(height: 8),
          ListenableBuilder(
            listenable: Listenable.merge([
              firstNameController,
              middleInitialController,
              lastNameController,
              suffixController,
            ]),
            builder: (context, _) {
              final formatted = formatFullName(
                first: firstNameController.text,
                middle: middleInitialController.text,
                last: lastNameController.text,
                suffix: suffixController.text,
              );
              if (formatted.isEmpty) return const SizedBox.shrink();

              return Container(
                margin: const EdgeInsets.only(top: 4),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: isDark
                      ? theme.colorScheme.surfaceContainerHigh
                      : AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.check_circle_outline_rounded,
                      size: 14,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Full Name: $formatted',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ],
    );
  }
}

/// Advanced Philippine Mobile Number Field with 11-digit enforcement
class AdvancePhoneField extends StatelessWidget {
  const AdvancePhoneField({
    super.key,
    required this.controller,
    this.label = 'Philippine Mobile Number',
    this.hint = '09XXXXXXXXX',
    this.isRequired = true,
    this.helperText =
        'Automated SMS appointment reminders will be dispatched to this 11-digit number.',
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final bool isRequired;
  final String? helperText;

  static final RegExp _phMobileRegex = RegExp(r'^(09|\+639)\d{9}$');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(label.toUpperCase(), style: theme.textTheme.labelLarge),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: const Text(
                '🇵🇭 PH 11-Digit',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          keyboardType: TextInputType.phone,
          maxLength: 11,
          buildCounter:
              (
                context, {
                required currentLength,
                required isFocused,
                maxLength,
              }) => null, // Hide character counter to keep UI clean
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.phone_android_rounded, size: 20),
                  const SizedBox(width: 6),
                  Text(
                    '+63',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onSurface,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    width: 1,
                    height: 18,
                    color: theme.colorScheme.outlineVariant,
                  ),
                ],
              ),
            ),
            suffixIcon: ListenableBuilder(
              listenable: controller,
              builder: (context, _) {
                final text = controller.text.trim();
                final isValid =
                    _phMobileRegex.hasMatch(text) ||
                    (text.length == 11 && text.startsWith('09'));

                if (text.isEmpty) return const SizedBox.shrink();
                return Icon(
                  isValid
                      ? Icons.check_circle_rounded
                      : Icons.error_outline_rounded,
                  size: 20,
                  color: isValid ? AppColors.success : AppColors.error,
                );
              },
            ),
          ),
          validator: (v) {
            if (v == null || v.trim().isEmpty) {
              return isRequired ? 'Contact number is required' : null;
            }
            final clean = v.trim();
            if (!clean.startsWith('09') && !clean.startsWith('+639')) {
              return 'Mobile number must start with 09 (e.g. 09171234567)';
            }
            if (clean.startsWith('09') && clean.length != 11) {
              return 'Please enter exactly 11 digits (e.g. 09171234567)';
            }
            return null;
          },
        ),
        if (helperText != null) ...[
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text(
              helperText!,
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 11,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Advanced Email Field with strict real email regex validation
class AdvanceEmailField extends StatelessWidget {
  const AdvanceEmailField({
    super.key,
    required this.controller,
    this.label = 'Email Address',
    this.hint = 'e.g. maria.santos@email.com',
    this.isRequired = true,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final bool isRequired;

  /// RFC-compliant real email regex with valid domain extension
  static final RegExp realEmailRegex = RegExp(
    r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
  );

  @override
  Widget build(BuildContext context) {
    return AppTextField(
      label: label,
      controller: controller,
      hint: hint,
      keyboardType: TextInputType.emailAddress,
      prefixIcon: Icons.alternate_email_rounded,
      validator: (v) {
        if (v == null || v.trim().isEmpty) {
          return isRequired ? 'Email address is required' : null;
        }
        final email = v.trim();
        if (!realEmailRegex.hasMatch(email)) {
          return 'Enter a valid real email address (e.g. name@domain.com)';
        }
        return null;
      },
    );
  }
}

/// Advanced Password Field with live strength checklist and visibility toggle
class AdvancePasswordField extends StatefulWidget {
  const AdvancePasswordField({
    super.key,
    required this.controller,
    this.label = 'Password',
    this.hint = 'Create a secure password',
    this.showStrengthChecklist = true,
    this.validator,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final bool showStrengthChecklist;
  final String? Function(String?)? validator;

  @override
  State<AdvancePasswordField> createState() => _AdvancePasswordFieldState();
}

class _AdvancePasswordFieldState extends State<AdvancePasswordField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppTextField(
          label: widget.label,
          controller: widget.controller,
          hint: widget.hint,
          obscureText: _obscure,
          prefixIcon: Icons.lock_outline_rounded,
          suffix: IconButton(
            icon: Icon(
              _obscure
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
              size: 20,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            onPressed: () => setState(() => _obscure = !_obscure),
          ),
          validator:
              widget.validator ??
              (v) {
                if (v == null || v.isEmpty) return 'Password is required';
                if (v.length < 8) {
                  return 'Password must be at least 8 characters';
                }
                return null;
              },
        ),
        if (widget.showStrengthChecklist) ...[
          const SizedBox(height: 8),
          ListenableBuilder(
            listenable: widget.controller,
            builder: (context, _) {
              final text = widget.controller.text;
              final hasMinLen = text.length >= 8;
              final hasUpper = text.contains(RegExp(r'[A-Z]'));
              final hasLower = text.contains(RegExp(r'[a-z]'));
              final hasNumOrSpecial = text.contains(
                RegExp(r'[0-9!@#$%^&*(),.?":{}|<>]'),
              );

              final score = [
                hasMinLen,
                hasUpper,
                hasLower,
                hasNumOrSpecial,
              ].where((b) => b).length;

              Color strengthColor = AppColors.error;
              String strengthText = 'Weak';
              if (score == 3) {
                strengthColor = AppColors.warning;
                strengthText = 'Moderate';
              } else if (score == 4) {
                strengthColor = AppColors.success;
                strengthText = 'Strong';
              }

              return Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark
                      ? theme.colorScheme.surfaceContainerHigh
                      : theme.colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(
                    color: theme.colorScheme.outlineVariant.withValues(
                      alpha: 0.5,
                    ),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Password Security: ',
                          style: TextStyle(
                            fontSize: 11,
                            color: theme.colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          text.isEmpty ? 'Not set' : strengthText,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: text.isEmpty
                                ? theme.colorScheme.onSurfaceVariant
                                : strengthColor,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '$score / 4 Met',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      child: LinearProgressIndicator(
                        value: text.isEmpty ? 0.0 : (score / 4.0),
                        minHeight: 4,
                        backgroundColor: theme.colorScheme.outlineVariant,
                        color: strengthColor,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      children: [
                        _RuleChip(label: '8+ chars', met: hasMinLen),
                        _RuleChip(label: '1 Uppercase (A-Z)', met: hasUpper),
                        _RuleChip(label: '1 Lowercase (a-z)', met: hasLower),
                        _RuleChip(
                          label: '1 Number / Symbol',
                          met: hasNumOrSpecial,
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ],
    );
  }
}

class _RuleChip extends StatelessWidget {
  const _RuleChip({required this.label, required this.met});
  final String label;
  final bool met;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          met ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
          size: 13,
          color: met
              ? AppColors.success
              : Theme.of(context).colorScheme.outline,
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: met ? FontWeight.w700 : FontWeight.w500,
            color: met
                ? AppColors.success
                : Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class RequestStatusBadge extends StatelessWidget {
  const RequestStatusBadge({
    super.key,
    required this.status,
    this.compact = false,
  });

  final RequestStatus status;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final (color, bg) = _colors(context);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 11,
        vertical: compact ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            status.label,
            style: TextStyle(
              fontSize: compact ? 11 : 12,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  (Color, Color) _colors(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    switch (status) {
      case RequestStatus.submitted:
        return (
          AppColors.info,
          isDark ? const Color(0xFF132338) : AppColors.infoLight,
        );
      case RequestStatus.processing:
        return (
          AppColors.warning,
          isDark ? const Color(0xFF33200D) : AppColors.warningLight,
        );
      case RequestStatus.ready:
        return (
          AppColors.success,
          isDark ? const Color(0xFF0F2E1E) : AppColors.successLight,
        );
      case RequestStatus.completed:
        return (
          AppColors.primary,
          isDark ? const Color(0xFF14243B) : AppColors.primaryLight,
        );
      case RequestStatus.rejected:
        return (
          AppColors.error,
          isDark ? const Color(0xFF331417) : AppColors.errorLight,
        );
    }
  }
}

class RequestStatusStepper extends StatelessWidget {
  const RequestStatusStepper({
    super.key,
    required this.status,
    this.rejectionReason,
  });

  final RequestStatus status;
  final String? rejectionReason;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (status == RequestStatus.rejected) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF2E1215) : const Color(0xFFFFF1F2),
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.cancel_rounded, color: AppColors.error, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Request Not Approved',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppColors.error,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    rejectionReason ??
                        'Please contact your Purok BHW or visit the Barangay Puyat Health Station for clarification.',
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark ? Colors.white70 : const Color(0xFF7F1D1D),
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final steps = [
      (RequestStatus.submitted, 'Submitted', Icons.send_rounded),
      (RequestStatus.processing, 'Processing', Icons.pending_actions_rounded),
      (RequestStatus.ready, 'Ready', Icons.verified_rounded),
      (RequestStatus.completed, 'Completed', Icons.check_circle_rounded),
    ];

    final currentIdx = switch (status) {
      RequestStatus.submitted => 0,
      RequestStatus.processing => 1,
      RequestStatus.ready => 2,
      RequestStatus.completed => 3,
      RequestStatus.rejected => -1,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: isDark
            ? Theme.of(context).colorScheme.surfaceContainerHigh
            : Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (int i = 0; i < steps.length; i++) ...[
                if (i > 0)
                  Expanded(
                    child: Container(
                      height: 2.5,
                      color: i <= currentIdx
                          ? AppColors.primary
                          : Theme.of(context).colorScheme.outlineVariant,
                    ),
                  ),
                _StepNode(
                  icon: steps[i].$3,
                  label: steps[i].$2,
                  isReached: i <= currentIdx,
                  isCurrent: i == currentIdx,
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Text(
            _nextStepHelper(status),
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.white70 : AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  String _nextStepHelper(RequestStatus status) {
    switch (status) {
      case RequestStatus.submitted:
        return 'Next step: Staff at Barangay Puyat Health Station will review your details.';
      case RequestStatus.processing:
        return 'Next step: Certificate/appointment is being prepared by your assigned BHW.';
      case RequestStatus.ready:
        return 'Next step: Ready! Please present your valid ID at Barangay Puyat Health Station.';
      case RequestStatus.completed:
        return 'Completed: Record successfully closed and archived.';
      case RequestStatus.rejected:
        return 'Action required: Please consult your Purok BHW.';
    }
  }
}

class _StepNode extends StatelessWidget {
  const _StepNode({
    required this.icon,
    required this.label,
    required this.isReached,
    required this.isCurrent,
  });

  final IconData icon;
  final String label;
  final bool isReached;
  final bool isCurrent;

  @override
  Widget build(BuildContext context) {
    final color = isReached
        ? AppColors.primary
        : Theme.of(context).colorScheme.outlineVariant;
    final iconColor = isReached
        ? Colors.white
        : Theme.of(context).colorScheme.onSurfaceVariant;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: isReached ? AppColors.primary : Colors.transparent,
            shape: BoxShape.circle,
            border: Border.all(
              color: isCurrent ? AppColors.primary : color,
              width: isCurrent ? 2 : 1.5,
            ),
            boxShadow: isCurrent
                ? [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.35),
                      blurRadius: 6,
                    ),
                  ]
                : null,
          ),
          child: Icon(icon, size: 14, color: iconColor),
        ),
        const SizedBox(height: 5),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: isCurrent ? FontWeight.w800 : FontWeight.w600,
            color: isReached
                ? Theme.of(context).colorScheme.onSurface
                : Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
