import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../providers/providers.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/layout_widgets.dart';

/// Shown when a parent signs in to the web system, which is for health
/// personnel. Parents use the PacketCare mobile app.
class MobileAppNoticeScreen extends ConsumerWidget {
  const MobileAppNoticeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return AuthLayout(
      title: 'Use the PacketCare app',
      subtitle: 'The web system is for barangay health personnel.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(
            Icons.phone_iphone_rounded,
            size: 48,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(height: 16),
          Text(
            'Parents can view their children’s immunization schedule, '
            'vaccination dates and reminders in the PacketCare mobile app.',
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: 12),
          Text(
            'Ask your Barangay Health Worker or the Barangay Puyat Health '
            'Station for the app, then sign in with this same account.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 24),
          PrimaryButton(
            label: 'Sign out',
            onPressed: () async {
              await ref.read(authStateProvider.notifier).logout();
              if (context.mounted) context.go('/login');
            },
          ),
        ],
      ),
    );
  }
}
