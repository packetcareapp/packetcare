import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../config/app_theme.dart';
import '../../config/constants.dart';
import '../../data/locations/location_data.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../services/pdf_report_generator.dart';
import '../../services/sms_service.dart';
import '../../widgets/admin_dialogs.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/layout_widgets.dart';
import '../../widgets/profile_dialogs.dart';
import '../parent/parent_screens.dart';

class BhwShell extends StatelessWidget {
  const BhwShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    return AppNavShell(
      navigationShell: navigationShell,
      items: const [
        AppNavItem(
          icon: Icons.home_outlined,
          activeIcon: Icons.home_rounded,
          label: 'Home',
        ),
        AppNavItem(
          icon: Icons.people_outline,
          activeIcon: Icons.people,
          label: 'Children',
        ),
        AppNavItem(
          icon: Icons.warning_amber_outlined,
          activeIcon: Icons.warning_amber,
          label: 'Defaulters',
        ),
        AppNavItem(
          icon: Icons.person_outline,
          activeIcon: Icons.person,
          label: 'Profile',
        ),
      ],
    );
  }
}

class BhwDashboardScreen extends ConsumerStatefulWidget {
  const BhwDashboardScreen({super.key});

  @override
  ConsumerState<BhwDashboardScreen> createState() => _BhwDashboardScreenState();
}

class _BhwDashboardScreenState extends ConsumerState<BhwDashboardScreen> {
  String? _selectedPurokId;

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authStateProvider).value;
    if (user == null) return const LoadingView();

    final effectiveBarangayId =
        (user.barangayId != null && user.barangayId!.isNotEmpty)
            ? user.barangayId!
            : LocationData.defaultBarangayId;
    final effectiveBarangayName = user.barangayName ?? 'Barangay Puyat';

    final children = ref.watch(
      childrenProvider(ChildFilter(barangayId: effectiveBarangayId)),
    );
    final syncStatus = ref.watch(syncStatusProvider);

    return children.when(
      loading: () => const LoadingView(),
      error: (_, _) => ErrorView(message: 'Failed to load data'),
      data: (list) {
        // Dynamic purok filtering
        final filteredList = _selectedPurokId == null
            ? list
            : list.where((c) => c.purokId == _selectedPurokId).toList();

        final dueCount = filteredList
            .where((c) => c.overallStatus == VaccineStatus.due)
            .length;
        final overdueCount = filteredList
            .where((c) => c.overallStatus == VaccineStatus.overdue)
            .length;
        final completedCount = filteredList
            .where((c) => c.overallStatus == VaccineStatus.completed)
            .length;
        final ficPercentage = filteredList.isEmpty
            ? 0.0
            : (completedCount / filteredList.length) * 100;
        final needsAttention = filteredList
            .where((c) =>
                c.overallStatus == VaccineStatus.overdue ||
                c.overallStatus == VaccineStatus.due)
            .toList();

        final availablePuroks =
            LocationData.puroksForBarangay(effectiveBarangayId);

        return HeroScrollPage(
          onRefresh: () async {
            await ref.read(dataRepositoryProvider).loadPersistedData();
            ref.invalidate(
              childrenProvider(ChildFilter(barangayId: effectiveBarangayId)),
            );
            ref.invalidate(defaultersProvider(effectiveBarangayId));
            ref.invalidate(coverageStatsProvider);
            ref.invalidate(syncStatusProvider);
            ref.invalidate(puroksProvider(effectiveBarangayId));
          },
          hero: ScreenHero(
            title: 'Hello, ${user.fullName.split(' ').first}',
            subtitle: '$effectiveBarangayName Health Post',
            badge: 'BHW',
            trailing: IconButton(
              icon: const Icon(Icons.sync, color: Colors.white),
              tooltip: 'Sync Hub',
              onPressed: () => context.push('/bhw/sync'),
            ),
            bottom: StatsBand(
              items: [
                StatItem(
                  value: '${filteredList.length}',
                  label: _selectedPurokId == null ? 'Residents' : 'In Purok',
                  icon: Icons.people_outline,
                  onTap: () => context.push('/bhw/children'),
                ),
                StatItem(
                  value: '$dueCount',
                  label: 'Due today',
                  color: AppColors.warning,
                  icon: Icons.schedule,
                  onTap: () => context.push('/bhw/children'),
                ),
                StatItem(
                  value: '$overdueCount',
                  label: 'Defaulters',
                  color: AppColors.error,
                  icon: Icons.warning_amber,
                  onTap: () => context.push('/bhw/defaulters'),
                ),
              ],
            ),
          ),
          children: [
            syncStatus.when(
              data: (status) => _SyncStatusCapsule(
                status: status,
                onTap: () => context.push('/bhw/sync'),
              ),
              loading: () => const SizedBox.shrink(),
              error: (_, _) => const SizedBox.shrink(),
            ),
            _BhwPurokFilterBar(
              puroks: availablePuroks,
              selectedPurokId: _selectedPurokId,
              totalChildrenCount: list.length,
              childCountForPurok: (pId) =>
                  list.where((c) => c.purokId == pId).length,
              onSelect: (pId) {
                HapticFeedback.selectionClick();
                setState(() => _selectedPurokId = pId);
              },
            ),
            Material(
              color: Colors.transparent,
              child: ExpansionTile(
                title: const Text('Coverage details'),
                tilePadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.pageHorizontal,
                ),
                children: [
                  _BhwBentoRadar(
                    overdueCount: overdueCount,
                    dueCount: dueCount,
                    ficPercentage: ficPercentage,
                    onDefaultersTap: () => context.push('/bhw/defaulters'),
                    onDueTap: () => context.push('/bhw/children'),
                  ),
                ],
              ),
            ),
            const _BhwQuickActionsBar(),
            _BhwCommunityRequestsTriageSection(
              currentStaffName: user.fullName,
            ),
            SectionHeader(
              title: _selectedPurokId == null
                  ? 'Needs attention'
                  : 'Needs attention · ${availablePuroks.firstWhere((p) => p.id == _selectedPurokId, orElse: () => availablePuroks.first).name}',
              actionLabel: 'View all (${needsAttention.length})',
              onAction: () => context.push('/bhw/children'),
            ),
            if (needsAttention.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.pageHorizontal,
                  vertical: 8,
                ),
                child: AccentSection(
                  accentColor: AppColors.success,
                  child: Row(
                    children: [
                      const Icon(Icons.check_circle_outline, color: AppColors.success),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'All residents are up to date.',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              ...needsAttention.take(3).map(
                    (child) => _BhwTriageCard(child: child),
                  ),
          ],
        );
      },
    );
  }
}

class _BhwPurokFilterBar extends StatelessWidget {
  const _BhwPurokFilterBar({
    required this.puroks,
    required this.selectedPurokId,
    required this.totalChildrenCount,
    required this.childCountForPurok,
    required this.onSelect,
  });

  final List<Purok> puroks;
  final String? selectedPurokId;
  final int totalChildrenCount;
  final int Function(String purokId) childCountForPurok;
  final ValueChanged<String?> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageHorizontal),
        children: [
          _buildChip(
            context,
            label: 'All Puroks (${puroks.length})',
            count: totalChildrenCount,
            isSelected: selectedPurokId == null,
            onTap: () => onSelect(null),
            isDark: isDark,
            theme: theme,
          ),
          const SizedBox(width: 8),
          ...puroks.map((purok) {
            final count = childCountForPurok(purok.id);
            final isSelected = selectedPurokId == purok.id;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: _buildChip(
                context,
                label: purok.name,
                count: count,
                isSelected: isSelected,
                onTap: () => onSelect(isSelected ? null : purok.id),
                isDark: isDark,
                theme: theme,
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildChip(
    BuildContext context, {
    required String label,
    required int count,
    required bool isSelected,
    required VoidCallback onTap,
    required bool isDark,
    required ThemeData theme,
  }) {
    final bgColor = isSelected
        ? AppColors.primary
        : (isDark
            ? theme.colorScheme.surfaceContainerHigh
            : theme.colorScheme.surfaceContainerLow);
    final textColor = isSelected ? Colors.white : theme.colorScheme.onSurface;
    final badgeBg = isSelected
        ? Colors.white.withValues(alpha: 0.22)
        : (isDark
            ? Colors.white.withValues(alpha: 0.1)
            : theme.colorScheme.outlineVariant);
    final badgeTextColor =
        isSelected ? Colors.white : theme.colorScheme.onSurfaceVariant;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(
              color: isSelected
                  ? AppColors.primary
                  : theme.colorScheme.outlineVariant.withValues(alpha: 0.8),
              width: 1.2,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.25),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                  color: textColor,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: badgeTextColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SyncStatusCapsule extends StatelessWidget {
  const _SyncStatusCapsule({required this.status, required this.onTap});
  final SyncStatus status;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isOffline = status == SyncStatus.offline;
    final isPending = status == SyncStatus.pending;
    final isFailed = status == SyncStatus.failed;
    final color = isFailed || isOffline
        ? AppColors.warning
        : (isPending ? AppColors.info : AppColors.success);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final label = isOffline
        ? 'Offline Mode Active · Changes Saved Locally'
        : (isPending
            ? 'Online · Changes Pending Cloud Sync'
            : (isFailed
                ? 'Sync Interrupted · Tap to Retry'
                : 'Cloud Synchronized · Database Up to Date'));

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: Container(
        margin: const EdgeInsets.symmetric(
          horizontal: AppSpacing.pageHorizontal,
          vertical: 6,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isDark
              ? color.withValues(alpha: 0.14)
              : color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: Icon(
                isOffline ? Icons.cloud_off : Icons.cloud_done_rounded,
                size: 16,
                color: color,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.white : color,
                ),
              ),
            ),
            const Icon(Icons.chevron_right, size: 16),
          ],
        ),
      ),
    );
  }
}

class _BhwBentoRadar extends StatelessWidget {
  const _BhwBentoRadar({
    required this.overdueCount,
    required this.dueCount,
    required this.ficPercentage,
    required this.onDefaultersTap,
    required this.onDueTap,
  });

  final int overdueCount;
  final int dueCount;
  final double ficPercentage;
  final VoidCallback onDefaultersTap;
  final VoidCallback onDueTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.pageHorizontal,
        vertical: 6,
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: onDefaultersTap,
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: isDark
                              ? [
                                  const Color(0xFF2C1518),
                                  const Color(0xFF1E1114)
                                ]
                              : [
                                  const Color(0xFFFFF1F2),
                                  const Color(0xFFFFE4E6)
                                ],
                        ),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: AppColors.error.withValues(alpha: 0.3),
                          width: 1.2,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: AppColors.error.withValues(alpha: 0.15),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.warning_amber_rounded,
                                  size: 16,
                                  color: AppColors.error,
                                ),
                              ),
                              const Spacer(),
                              const Icon(
                                Icons.arrow_forward,
                                size: 14,
                                color: AppColors.error,
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            '$overdueCount',
                            style: const TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w900,
                              color: AppColors.error,
                              letterSpacing: -0.5,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Defaulters',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'Follow-up needed',
                            style:
                                theme.textTheme.bodySmall?.copyWith(fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: onDueTap,
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: isDark
                              ? [
                                  const Color(0xFF2B2012),
                                  const Color(0xFF1F170B)
                                ]
                              : [
                                  const Color(0xFFFFFBEB),
                                  const Color(0xFFFEF3C7)
                                ],
                        ),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: AppColors.warning.withValues(alpha: 0.35),
                          width: 1.2,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color:
                                      AppColors.warning.withValues(alpha: 0.15),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.schedule_rounded,
                                  size: 16,
                                  color: AppColors.warning,
                                ),
                              ),
                              const Spacer(),
                              const Icon(
                                Icons.arrow_forward,
                                size: 14,
                                color: AppColors.warning,
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            '$dueCount',
                            style: const TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w900,
                              color: AppColors.warning,
                              letterSpacing: -0.5,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Due Today',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'Scheduled visits',
                            style:
                                theme.textTheme.bodySmall?.copyWith(fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: theme.colorScheme.outlineVariant),
            ),
            child: Row(
              children: [
                ProgressRing(
                  progress: ficPercentage,
                  size: 52,
                  label: '${ficPercentage.toInt()}%',
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text(
                            'Fully Immunized (FIC)',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            'Target: 95%',
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 11,
                              color: AppColors.success,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ProgressBar(
                        progress: ficPercentage,
                        height: 6,
                        color: ficPercentage >= 80
                            ? AppColors.success
                            : AppColors.primary,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BhwQuickActionsBar extends StatelessWidget {
  const _BhwQuickActionsBar();

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.pageHorizontal,
        vertical: 8,
      ),
      child: Row(
        children: [
          _buildPill(
            context,
            icon: Icons.person_add_rounded,
            label: 'Register Infant',
            color: AppColors.primary,
            onTap: () => context.push('/bhw/register-child'),
          ),
          const SizedBox(width: 8),
          _buildPill(
            context,
            icon: Icons.vaccines_rounded,
            label: 'Record Dose',
            color: AppColors.success,
            onTap: () => context.push('/bhw/record-vaccination'),
          ),
          const SizedBox(width: 8),
          _buildPill(
            context,
            icon: Icons.campaign_rounded,
            label: 'Broadcast SMS',
            color: AppColors.warning,
            onTap: () => context.push('/bhw/defaulters'),
          ),
          const SizedBox(width: 8),
          _buildPill(
            context,
            icon: Icons.search_rounded,
            label: 'Search Roster',
            color: AppColors.info,
            onTap: () => context.push('/bhw/search'),
          ),
        ],
      ),
    );
  }

  Widget _buildPill(
    BuildContext context, {
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: isDark
                ? color.withValues(alpha: 0.16)
                : color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(color: color.withValues(alpha: 0.3)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BhwTriageCard extends StatelessWidget {
  const _BhwTriageCard({required this.child});
  final Child child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isOverdue = child.overallStatus == VaccineStatus.overdue;

    return Container(
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.pageHorizontal,
        vertical: 6,
      ),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isOverdue
              ? AppColors.error.withValues(alpha: 0.35)
              : AppColors.warning.withValues(alpha: 0.35),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: (isOverdue ? AppColors.error : AppColors.warning)
                      .withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    child.fullName.isNotEmpty
                        ? child.fullName[0].toUpperCase()
                        : 'C',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: isOverdue ? AppColors.error : AppColors.warning,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      child.fullName,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${child.ageLabel} · ${child.purokName ?? "Purok"} · ${child.guardianName ?? "Guardian"}',
                      style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              StatusChip(status: child.overallStatus, compact: true),
            ],
          ),
          const SizedBox(height: 10),
          const Divider(height: 1),
          const SizedBox(height: 8),
          Row(
            children: [
              if (child.contactNumber != null &&
                  child.contactNumber!.trim().isNotEmpty) ...[
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 34),
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  icon: const Icon(Icons.call, size: 14),
                  label: const Text('Call', style: TextStyle(fontSize: 12)),
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Calling ${child.guardianName ?? "Guardian"}: ${child.contactNumber}',
                        ),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  },
                ),
                const SizedBox(width: 8),
              ],
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 34),
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                icon: const Icon(Icons.badge_outlined, size: 14),
                label: const Text('Profile', style: TextStyle(fontSize: 12)),
                onPressed: () => context.push('/bhw/child/${child.id}'),
              ),
              const Spacer(),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 34),
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  backgroundColor: AppColors.success,
                ),
                icon: const Icon(Icons.vaccines, size: 14),
                label: const Text('Record', style: TextStyle(fontSize: 12)),
                onPressed: () => context.push(
                  '/bhw/record-vaccination?childId=${child.id}',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class BhwChildrenListScreen extends ConsumerStatefulWidget {
  const BhwChildrenListScreen({super.key});

  @override
  ConsumerState<BhwChildrenListScreen> createState() =>
      _BhwChildrenListScreenState();
}

class _BhwChildrenListScreenState extends ConsumerState<BhwChildrenListScreen> {
  final _searchController = TextEditingController();
  VaccineStatus? _statusFilter;
  String? _selectedPurok;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authStateProvider).value;
    if (user == null) return const LoadingView();

    final childrenAsync = ref.watch(
      childrenProvider(
        ChildFilter(
          barangayId: user.barangayId,
          status: _statusFilter,
        ),
      ),
    );

    return ShellTabPage(
      header: PageHeaderBar(
        title: 'Resident records',
        actions: [
          IconButton(
            icon: const Icon(Icons.person_add_outlined),
            tooltip: 'Register resident',
            onPressed: () => context.push('/bhw/register-child'),
          ),
          IconButton(
            icon: const Icon(Icons.vaccines_outlined),
            tooltip: 'Record dose',
            onPressed: () => context.push('/bhw/record-vaccination'),
          ),
        ],
      ),
      body: childrenAsync.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: e.toString()),
        data: (list) {
          final puroks = list
              .map((c) => c.purokName)
              .whereType<String>()
              .where((p) => p.isNotEmpty)
              .toSet()
              .toList()
            ..sort();

          final query = _searchController.text.trim().toLowerCase();
          final filtered = list.where((c) {
            if (_selectedPurok != null && c.purokName != _selectedPurok) {
              return false;
            }
            if (query.isNotEmpty) {
              final nameMatch = c.fullName.toLowerCase().contains(query);
              final guardianMatch =
                  (c.guardianName ?? '').toLowerCase().contains(query);
              final purokMatch =
                  (c.purokName ?? '').toLowerCase().contains(query);
              if (!nameMatch && !guardianMatch && !purokMatch) return false;
            }
            return true;
          }).toList();

          return Column(
            children: [
              const SizedBox(height: 12),
              AppSearchBar(
                controller: _searchController,
                hint: 'Search by resident or guardian...',
                onChanged: (_) => setState(() {}),
                onFilter: _showFilter,
              ),
              const SizedBox(height: 6),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.pageHorizontal,
                  vertical: 4,
                ),
                child: Row(
                  children: [
                    FilterChip(
                      label: Text('All (${list.length})'),
                      selected: _selectedPurok == null && _statusFilter == null,
                      onSelected: (_) {
                        setState(() {
                          _selectedPurok = null;
                          _statusFilter = null;
                        });
                      },
                    ),
                    const SizedBox(width: 6),
                    for (final p in puroks) ...[
                      FilterChip(
                        label: Text(p),
                        selected: _selectedPurok == p,
                        onSelected: (selected) {
                          setState(() {
                            _selectedPurok = selected ? p : null;
                          });
                        },
                      ),
                      const SizedBox(width: 6),
                    ],
                    FilterChip(
                      label: const Text('Overdue Only'),
                      selected: _statusFilter == VaccineStatus.overdue,
                      selectedColor: AppColors.errorLight,
                      labelStyle: TextStyle(
                        color: _statusFilter == VaccineStatus.overdue
                            ? AppColors.error
                            : null,
                        fontWeight: _statusFilter == VaccineStatus.overdue
                            ? FontWeight.bold
                            : null,
                      ),
                      onSelected: (selected) {
                        setState(() {
                          _statusFilter =
                              selected ? VaccineStatus.overdue : null;
                        });
                      },
                    ),
                    const SizedBox(width: 6),
                    FilterChip(
                      label: const Text('Due Only'),
                      selected: _statusFilter == VaccineStatus.due,
                      selectedColor: AppColors.warningLight,
                      labelStyle: TextStyle(
                        color: _statusFilter == VaccineStatus.due
                            ? AppColors.warning
                            : null,
                        fontWeight: _statusFilter == VaccineStatus.due
                            ? FontWeight.bold
                            : null,
                      ),
                      onSelected: (selected) {
                        setState(() {
                          _statusFilter = selected ? VaccineStatus.due : null;
                        });
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Expanded(
                child: filtered.isEmpty
                    ? const EmptyState(message: 'No matching residents found.')
                    : ListView.builder(
                        padding: const EdgeInsets.only(bottom: 24, top: 4),
                        itemCount: filtered.length,
                        itemBuilder: (_, i) {
                          final child = filtered[i];
                          return _BhwResidentCard(child: child);
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showFilter() {
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => SafeArea(
        top: false,
        child: Material(
          color: theme.colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              12,
              20,
              16 + MediaQuery.of(ctx).padding.bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4.5,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Filter by Status',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (_statusFilter != null)
                      TextButton(
                        onPressed: () {
                          setState(() => _statusFilter = null);
                          Navigator.pop(ctx);
                        },
                        child: const Text('Reset'),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                leading: Icon(
                  Icons.all_inclusive_rounded,
                  color: _statusFilter == null
                      ? AppColors.primary
                      : theme.colorScheme.onSurfaceVariant,
                ),
                title: const Text('All Statuses'),
                trailing: _statusFilter == null
                    ? const Icon(Icons.check, color: AppColors.primary)
                    : null,
                onTap: () {
                  setState(() => _statusFilter = null);
                  Navigator.pop(ctx);
                },
              ),
              ...VaccineStatus.values.map(
                (s) => ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  leading: StatusChip(status: s, compact: true),
                  title: Text(s.label),
                  trailing: _statusFilter == s
                      ? const Icon(Icons.check, color: AppColors.primary)
                      : null,
                  onTap: () {
                    setState(() => _statusFilter = s);
                    Navigator.pop(ctx);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  }
}

class _BhwResidentCard extends StatelessWidget {
  const _BhwResidentCard({required this.child});
  final Child child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusColor = child.overallStatus == VaccineStatus.completed
        ? AppColors.success
        : (child.overallStatus == VaccineStatus.overdue
            ? AppColors.error
            : AppColors.warning);

    return Container(
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.pageHorizontal,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: theme.colorScheme.outlineVariant,
          width: 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => context.push('/bhw/child/${child.id}'),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: statusColor.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Center(
                    child: Text(
                      child.fullName.isNotEmpty
                          ? child.fullName[0].toUpperCase()
                          : 'R',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: statusColor,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              child.fullName,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          StatusChip(status: child.overallStatus, compact: true),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${child.ageLabel} · ${child.purokName ?? "Purok"} · Guardian: ${child.guardianName ?? "Not specified"}',
                        style: theme.textTheme.bodySmall?.copyWith(fontSize: 12),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.chevron_right, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SearchChildScreen extends ConsumerStatefulWidget {
  const SearchChildScreen({super.key, this.isPicker = false});

  final bool isPicker;

  @override
  ConsumerState<SearchChildScreen> createState() => _SearchChildScreenState();
}

class _SearchChildScreenState extends ConsumerState<SearchChildScreen> {
  final _controller = TextEditingController();
  List<Child> _results = [];
  bool _searching = false;

  Future<void> _search() async {
    setState(() => _searching = true);
    final user = ref.read(authStateProvider).value;
    _results = await ref
        .read(dataRepositoryProvider)
        .searchChildren(query: _controller.text, barangayId: user?.barangayId);
    setState(() => _searching = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Search Resident')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    decoration: const InputDecoration(
                      hintText: 'Search by name...',
                    ),
                    onSubmitted: (_) => _search(),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(icon: const Icon(Icons.search), onPressed: _search),
              ],
            ),
          ),
          if (_searching)
            const Expanded(child: LoadingView())
          else if (_results.isEmpty)
            const Expanded(
              child: EmptyState(message: 'Search for a resident record.'),
            )
          else
            Expanded(
              child: ListView.builder(
                itemCount: _results.length,
                itemBuilder: (_, i) {
                  final child = _results[i];
                  return ListRow(
                    title: child.fullName,
                    subtitle:
                        '${child.barangayName} · ${child.contactNumber ?? ''}',
                    trailing: StatusChip(status: child.overallStatus),
                    onTap: () {
                      if (widget.isPicker) {
                        context.pop(child.id);
                      } else {
                        context.push('/bhw/child/${child.id}');
                      }
                    },
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class RecordVaccinationScreen extends ConsumerStatefulWidget {
  const RecordVaccinationScreen({super.key, this.childId, this.vaccineId});

  final String? childId;
  final String? vaccineId;

  @override
  ConsumerState<RecordVaccinationScreen> createState() =>
      _RecordVaccinationScreenState();
}

class _RecordVaccinationScreenState
    extends ConsumerState<RecordVaccinationScreen> {
  Child? _child;
  List<ImmunizationSchedule> _pendingSchedules = [];
  final Set<String> _selectedScheduleIds = {};
  DateTime? _dateGiven;
  final _remarksController = TextEditingController();
  bool _loading = false;
  bool _loadingSchedules = false;

  @override
  void initState() {
    super.initState();
    _dateGiven = DateTime.now();
    if (widget.childId != null) {
      _loadChild(widget.childId!);
    }
  }

  Future<void> _loadChild(String childId) async {
    setState(() => _loading = true);
    final child = await ref
        .read(dataRepositoryProvider)
        .getChild(childId);
    if (!mounted) return;
    setState(() {
      _child = child;
      _loading = false;
    });
    if (child != null) {
      await _loadSchedules(child.id);
    }
  }

  Future<void> _loadSchedules(String childId) async {
    setState(() => _loadingSchedules = true);
    final schedules = await ref
        .read(dataRepositoryProvider)
        .getSchedules(childId);
    if (!mounted) return;
    final pending = schedules
        .where((s) => s.status != VaccineStatus.completed)
        .toList();
    setState(() {
      _pendingSchedules = pending;
      _selectedScheduleIds.clear();
      if (widget.vaccineId != null) {
        final match = pending
            .where((s) => s.vaccineId == widget.vaccineId)
            .firstOrNull;
        if (match != null) {
          _selectedScheduleIds.add(match.id);
        }
      }
      if (_selectedScheduleIds.isEmpty && pending.isNotEmpty) {
        final dueOrOverdue = pending
            .where((s) =>
                s.status == VaccineStatus.overdue ||
                s.status == VaccineStatus.due)
            .toList();
        if (dueOrOverdue.isNotEmpty) {
          _selectedScheduleIds.add(dueOrOverdue.first.id);
        } else {
          _selectedScheduleIds.add(pending.first.id);
        }
      }
      _loadingSchedules = false;
    });
  }

  @override
  void dispose() {
    _remarksController.dispose();
    super.dispose();
  }

  Future<void> _save({bool offline = false}) async {
    if (_child == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a child')),
      );
      return;
    }
    if (_selectedScheduleIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Select a vaccine dose'),
        ),
      );
      return;
    }
    if (_dateGiven == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select the date given')),
      );
      return;
    }

    setState(() => _loading = true);
    final user = ref.read(authStateProvider).value!;
    final repo = ref.read(dataRepositoryProvider);
    final syncService = ref.read(syncServiceProvider);

    final selectedSchedules = _pendingSchedules
        .where((s) => _selectedScheduleIds.contains(s.id))
        .toList();

    for (final schedule in selectedSchedules) {
      final record = ImmunizationRecord(
        id: repo.generateId(),
        childId: _child!.id,
        vaccineId: schedule.vaccineId,
        vaccineName: schedule.vaccineName,
        scheduledDate: schedule.scheduledDate,
        dateGiven: _dateGiven,
        recordedBy: user.id,
        status: VaccineStatus.completed,
        remarks: _remarksController.text.trim().isNotEmpty
            ? _remarksController.text.trim()
            : null,
        syncStatus: offline ? SyncStatus.pending : SyncStatus.synced,
        createdAt: DateTime.now(),
      );

      await repo.recordVaccination(
        record: record,
        schedule: schedule.copyWith(
          status: VaccineStatus.completed,
          dateGiven: _dateGiven,
        ),
      );

      if (offline) {
        await syncService.saveRecordOffline(record);
      }
    }

    // Dispatch real-time push notification to parent
    if (_child!.parentId != null &&
        _child!.parentId!.isNotEmpty &&
        selectedSchedules.isNotEmpty) {
      final vaccineNames =
          selectedSchedules.map((s) => s.vaccineName ?? 'Vaccine').join(', ');
      await repo.createNotification(
        userId: _child!.parentId!,
        childId: _child!.id,
        title: 'Vaccine Administered: ${_child!.fullName}',
        message:
            '$vaccineNames administered on ${DateFormat.yMMMd().format(_dateGiven!)} at Barangay Puyat Health Center.',
        type: NotificationType.update,
      );
    }

    ref.invalidate(schedulesProvider(_child!.id));
    ref.invalidate(childrenProvider);
    ref.invalidate(coverageStatsProvider);
    ref.invalidate(childProvider(_child!.id));
    ref.invalidate(defaultersProvider(null));
    if (user.barangayId != null) {
      ref.invalidate(defaultersProvider(user.barangayId));
    }

    if (mounted) {
      final count = selectedSchedules.length;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            offline
                ? '$count dose(s) saved offline and queued for sync'
                : '$count dose(s) recorded successfully',
          ),
          backgroundColor: AppColors.success,
        ),
      );
      context.pop();
    }
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Record Vaccination')),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_child == null)
                    Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(
                          color: Theme.of(context).colorScheme.outlineVariant,
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          children: [
                            const Icon(
                              Icons.person_search_outlined,
                              size: 48,
                              color: AppColors.primary,
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'Select Resident to Record',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Choose a registered child to view due vaccines and record administration.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                color: Theme.of(context).colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 20),
                            PrimaryButton(
                              label: 'Search & Select Child',
                              onPressed: () async {
                                final id = await context.push<String>(
                                  '/bhw/search?picker=true',
                                );
                                if (id != null && context.mounted) {
                                  _loadChild(id);
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                    )
                  else ...[
                    Card(
                      elevation: 0,
                      color: Theme.of(context)
                          .colorScheme
                          .surfaceContainerHighest
                          .withValues(alpha: 0.5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(
                          color: Theme.of(context).colorScheme.outlineVariant,
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 24,
                              backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                              child: const Icon(
                                Icons.child_care,
                                color: AppColors.primary,
                                size: 28,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _child!.fullName,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Born: ${DateFormat.yMMMd().format(_child!.dateOfBirth)} · ${_child!.sex.toUpperCase()}',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                  Text(
                                    '${_child!.purokName != null ? "${_child!.purokName}, " : ""}${_child!.barangayName ?? ""}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (widget.childId == null)
                              TextButton.icon(
                                icon: const Icon(Icons.swap_horiz, size: 18),
                                label: const Text('Change'),
                                onPressed: () async {
                                  final id = await context.push<String>(
                                    '/bhw/search?picker=true',
                                  );
                                  if (id != null && context.mounted) {
                                    _loadChild(id);
                                  }
                                },
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Vaccines Administered',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (_pendingSchedules.isNotEmpty)
                          Text(
                            '${_selectedScheduleIds.length} of ${_pendingSchedules.length} selected',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primary,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Check all doses co-administered during this health center visit.',
                      style: TextStyle(
                        fontSize: 13,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (_pendingSchedules.isNotEmpty)
                      Wrap(
                        spacing: 8,
                        children: [
                          ActionChip(
                            label: const Text('Select Due / Overdue'),
                            avatar: const Icon(Icons.playlist_add_check, size: 16),
                            onPressed: () {
                              setState(() {
                                final dueOrOverdue = _pendingSchedules
                                    .where((s) =>
                                        s.status == VaccineStatus.overdue ||
                                        s.status == VaccineStatus.due)
                                    .map((s) => s.id);
                                _selectedScheduleIds.addAll(dueOrOverdue);
                              });
                            },
                          ),
                          ActionChip(
                            label: const Text('Select All'),
                            onPressed: () {
                              setState(() {
                                _selectedScheduleIds.addAll(
                                  _pendingSchedules.map((s) => s.id),
                                );
                              });
                            },
                          ),
                          if (_selectedScheduleIds.isNotEmpty)
                            ActionChip(
                              label: const Text('Clear'),
                              onPressed: () {
                                setState(() {
                                  _selectedScheduleIds.clear();
                                });
                              },
                            ),
                        ],
                      ),
                    const SizedBox(height: 12),
                    if (_loadingSchedules)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: CircularProgressIndicator(),
                        ),
                      )
                    else if (_pendingSchedules.isEmpty)
                      Card(
                        elevation: 0,
                        color: AppColors.successLight,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Padding(
                          padding: EdgeInsets.all(16),
                          child: Row(
                            children: [
                              Icon(Icons.check_circle, color: AppColors.success),
                              SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'All scheduled vaccines for this resident have already been completed.',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.success,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      Card(
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(
                            color: Theme.of(context).colorScheme.outlineVariant,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _pendingSchedules.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (context, i) {
                            final s = _pendingSchedules[i];
                            final isSelected = _selectedScheduleIds.contains(s.id);
                            return CheckboxListTile(
                              value: isSelected,
                              title: Text(
                                s.vaccineName ?? 'Vaccine Dose',
                                style: TextStyle(
                                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                ),
                              ),
                              subtitle: Text(
                                'Scheduled: ${DateFormat.yMMMd().format(s.scheduledDate)}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                                ),
                              ),
                              secondary: StatusChip(
                                status: s.status,
                                compact: true,
                              ),
                              onChanged: (checked) {
                                setState(() {
                                  if (checked == true) {
                                    _selectedScheduleIds.add(s.id);
                                  } else {
                                    _selectedScheduleIds.remove(s.id);
                                  }
                                });
                              },
                            );
                          },
                        ),
                      ),
                    const SizedBox(height: 20),
                    const Text(
                      'Administration Details',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    AppTextField(
                      label: 'Date Given',
                      readOnly: true,
                      controller: TextEditingController(
                        text: _dateGiven != null
                            ? DateFormat('MMMM d, yyyy').format(_dateGiven!)
                            : '',
                      ),
                      onTap: () async {
                        final earliestAllowed = _child?.dateOfBirth ?? DateTime(2015);
                        final date = await showDatePicker(
                          context: context,
                          initialDate: _dateGiven ?? DateTime.now(),
                          firstDate: earliestAllowed,
                          lastDate: DateTime.now(),
                        );
                        if (date != null) setState(() => _dateGiven = date);
                      },
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      label: 'Clinical Remarks / Notes',
                      controller: _remarksController,
                      maxLines: 2,
                      hint: 'Remarks or batch number',
                    ),
                    const SizedBox(height: 24),
                    PrimaryButton(
                      label: _selectedScheduleIds.isEmpty
                          ? 'Select Doses to Save'
                          : 'Save ${_selectedScheduleIds.length} Vaccination${_selectedScheduleIds.length > 1 ? "s" : ""}',
                      onPressed: _selectedScheduleIds.isEmpty ? null : _save,
                      isLoading: _loading,
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: (_loading || _selectedScheduleIds.isEmpty)
                          ? null
                          : () => _save(offline: true),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        _selectedScheduleIds.isEmpty
                            ? 'Save Offline'
                            : 'Save ${_selectedScheduleIds.length} Offline (Queue Sync)',
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class UpdateRecordScreen extends ConsumerWidget {
  const UpdateRecordScreen({super.key, required this.childId});

  final String childId;

  void _onScheduleTapped(
    BuildContext context,
    WidgetRef ref,
    Child child,
    ImmunizationSchedule s,
  ) {
    final theme = Theme.of(context);
    if (s.status == VaccineStatus.completed) {
      showModalBottomSheet(
        context: context,
        useSafeArea: true,
        backgroundColor: Colors.transparent,
        builder: (ctx) => SafeArea(
          top: false,
          child: Material(
            color: theme.colorScheme.surface,
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(28)),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                12,
                20,
                16 + MediaQuery.of(ctx).padding.bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 4.5,
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.outlineVariant,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                  Text(
                    s.vaccineName ?? 'Vaccine Dose',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Given on: ${s.dateGiven != null ? DateFormat.yMMMd().format(s.dateGiven!) : "Recorded"}${s.remarks != null && s.remarks!.isNotEmpty ? "\nRemarks: ${s.remarks}" : ""}',
                    style: TextStyle(color: theme.colorScheme.onSurfaceVariant, fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    leading: const Icon(
                      Icons.edit_calendar_outlined,
                      color: AppColors.primary,
                    ),
                    title: const Text('Edit Dose'),
                    onTap: () {
                      Navigator.pop(ctx);
                      _showEditDoseDialog(context, ref, child, s);
                    },
                  ),
                  ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    leading: const Icon(
                      Icons.undo_outlined,
                      color: AppColors.error,
                    ),
                    title: const Text('Mark Dose Not Given'),
                    subtitle: const Text(
                      'Reverts dose back to pending / overdue',
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      _showRevertDoseConfirmation(context, ref, child, s);
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    } else {
      showModalBottomSheet(
        context: context,
        useSafeArea: true,
        backgroundColor: Colors.transparent,
        builder: (ctx) => SafeArea(
          top: false,
          child: Material(
            color: theme.colorScheme.surface,
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(28)),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                12,
                20,
                16 + MediaQuery.of(ctx).padding.bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 4.5,
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.outlineVariant,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                  Text(
                    s.vaccineName ?? 'Vaccine Dose',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Scheduled: ${DateFormat.yMMMd().format(s.scheduledDate)} · Status: ${s.status.label}',
                    style: TextStyle(color: theme.colorScheme.onSurfaceVariant, fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    leading: const Icon(
                      Icons.vaccines_outlined,
                      color: AppColors.success,
                    ),
                    title: const Text('Record Dose'),
                    onTap: () {
                      Navigator.pop(ctx);
                      context.push(
                        '/bhw/record-vaccination?childId=${child.id}&vaccineId=${s.vaccineId}',
                      );
                    },
                  ),
                  ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    leading: const Icon(
                      Icons.calendar_month_outlined,
                      color: AppColors.primary,
                    ),
                    title: const Text('Reschedule Dose'),
                    onTap: () async {
                      Navigator.pop(ctx);
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: s.scheduledDate,
                        firstDate: DateTime(2018),
                        lastDate: DateTime.now().add(const Duration(days: 730)),
                      );
                      if (picked != null) {
                        await ref
                            .read(dataRepositoryProvider)
                            .updateSchedule(s.copyWith(scheduledDate: picked));
                        ref.invalidate(schedulesProvider(child.id));
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Schedule updated')),
                          );
                        }
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
  }

  void _showEditDoseDialog(
    BuildContext context,
    WidgetRef ref,
    Child child,
    ImmunizationSchedule s,
  ) {
    DateTime dateGiven = s.dateGiven ?? DateTime.now();
    final remarksController = TextEditingController(text: s.remarks ?? '');
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text('Edit ${s.vaccineName}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppTextField(
                label: 'Date Given',
                readOnly: true,
                controller: TextEditingController(
                  text: DateFormat.yMMMd().format(dateGiven),
                ),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: dateGiven,
                    firstDate: DateTime(2018),
                    lastDate: DateTime.now(),
                  );
                  if (picked != null) {
                    setDialogState(() => dateGiven = picked);
                  }
                },
              ),
              const SizedBox(height: 12),
              AppTextField(
                label: 'Remarks',
                controller: remarksController,
                maxLines: 2,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                await ref
                    .read(dataRepositoryProvider)
                    .updateVaccinationRecord(
                      childId: child.id,
                      scheduleId: s.id,
                      dateGiven: dateGiven,
                      remarks: remarksController.text.trim(),
                    );
                ref.invalidate(schedulesProvider(child.id));
                ref.invalidate(coverageStatsProvider);
                if (context.mounted) {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Vaccination record updated')),
                  );
                }
              },
              child: const Text('Save Changes'),
            ),
          ],
        ),
      ),
    );
  }

  void _showRevertDoseConfirmation(
    BuildContext context,
    WidgetRef ref,
    Child child,
    ImmunizationSchedule s,
  ) {
    String selectedReason = 'Data entry error / wrong resident';
    final customReasonController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: AppColors.error),
              SizedBox(width: 8),
              Text('Revert Vaccination'),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Are you sure you want to mark ${s.vaccineName} as unadministered for ${child.fullName}?\n\nThis will remove the completion record and set the schedule back to pending / overdue.',
                  style: const TextStyle(fontSize: 14),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Clinical Justification (Required):',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  decoration: const InputDecoration(labelText: 'Reason for Reversion'),
                  initialValue: selectedReason,
                  items: const [
                    DropdownMenuItem(
                      value: 'Data entry error / wrong resident',
                      child: Text('Data entry error / wrong resident'),
                    ),
                    DropdownMenuItem(
                      value: 'Incorrect vaccine or dose recorded',
                      child: Text('Incorrect vaccine or dose recorded'),
                    ),
                    DropdownMenuItem(
                      value: 'Dose rejected / patient contraindication',
                      child: Text('Dose rejected / patient contraindication'),
                    ),
                    DropdownMenuItem(
                      value: 'Other reason',
                      child: Text('Other reason'),
                    ),
                  ],
                  onChanged: (v) => setDlgState(() => selectedReason = v ?? selectedReason),
                ),
                if (selectedReason == 'Other reason') ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: customReasonController,
                    decoration: const InputDecoration(
                      labelText: 'Specify reason',
                      hintText: 'Enter specific details...',
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.error),
              onPressed: () async {
                final reason = selectedReason == 'Other reason'
                    ? customReasonController.text.trim()
                    : selectedReason;
                Navigator.pop(ctx);
                final currentUser = ref.read(authStateProvider).value;
                await ref.read(dataRepositoryProvider).revertVaccination(
                  childId: child.id,
                  scheduleId: s.id,
                  reason: reason.isNotEmpty ? reason : 'Administrative correction',
                  revertedBy: currentUser?.fullName ?? 'BHW Staff',
                );
                ref.invalidate(schedulesProvider(child.id));
                ref.invalidate(childrenProvider);
                ref.invalidate(coverageStatsProvider);
                ref.invalidate(childProvider(child.id));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Dose reverted (${reason.isNotEmpty ? reason : "Reverted"})'),
                    ),
                  );
                }
              },
              child: const Text('Revert Dose'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final childAsync = ref.watch(childProvider(childId));
    final schedules = ref.watch(schedulesProvider(childId));

    return Scaffold(
      appBar: AppBar(title: const Text('Update Record')),
      body: SafeArea(
        top: false,
        child: childAsync.when(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorView(message: e.toString()),
          data: (child) {
            if (child == null) {
              return const EmptyState(message: 'Child not found');
            }
            return schedules.when(
              loading: () => const LoadingView(),
              error: (e, _) => ErrorView(message: e.toString()),
              data: (list) => ListView(
                children: [
                  ListRow(
                    title: 'Child',
                    subtitle: child.fullName,
                    showDivider: true,
                  ),
                  const SectionHeader(title: 'Vaccination Records'),
                  ...list.map(
                    (s) => ListRow(
                      title: s.vaccineName ?? '',
                      subtitle:
                          '${s.status.label} · ${DateFormat('MMM d, yyyy').format(s.scheduledDate)}'
                          '${s.dateGiven != null ? "\nAdministered: ${DateFormat.yMMMd().format(s.dateGiven!)}" : ""}',
                      trailing: StatusChip(status: s.status),
                      onTap: () => _onScheduleTapped(context, ref, child, s),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class DefaulterListScreen extends ConsumerStatefulWidget {
  const DefaulterListScreen({super.key});

  @override
  ConsumerState<DefaulterListScreen> createState() => _DefaulterListScreenState();
}

class _DefaulterListScreenState extends ConsumerState<DefaulterListScreen> {
  final _searchController = TextEditingController();
  bool _urgentOnly = false;
  bool _isBroadcasting = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _sendSingleSms(BuildContext context, DefaulterEntry d) async {
    final phone = d.child.contactNumber?.trim();
    if (phone == null || phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No contact number on file for this child'),
          backgroundColor: AppColors.warning,
        ),
      );
      return;
    }

    final sent = await SmsService().sendVaccineReminder(
      phoneNumber: phone,
      childName: d.child.fullName,
      vaccineName: d.missedSchedule.vaccineName ?? '',
      daysOverdue: d.daysOverdue,
    );

    // Also dispatch real-time push notification
    if (d.child.parentId != null && d.child.parentId!.isNotEmpty) {
      await ref.read(dataRepositoryProvider).createNotification(
        userId: d.child.parentId!,
        childId: d.child.id,
        title: 'Overdue Alert: ${d.child.fullName}',
        message:
            '${d.missedSchedule.vaccineName ?? "Vaccine"} is ${d.daysOverdue} days overdue. Visit Barangay Puyat Health Center.',
        type: NotificationType.overdue,
      );
    }

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            sent
                ? 'Reminder dispatched to $phone'
                : 'Failed to dispatch SMS reminder. Check connection or SMS credits.',
          ),
          backgroundColor: sent ? AppColors.success : AppColors.error,
        ),
      );
    }
  }

  Future<void> _recordFollowUp(
    BuildContext context,
    WidgetRef ref,
    DefaulterEntry d,
    AppUser user,
  ) async {
    final notesController = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: const Text('Record Follow-up'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Mark follow-up completed for ${d.child.fullName} (${d.missedSchedule.vaccineName}).',
              style: const TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: notesController,
              decoration: const InputDecoration(
                labelText: 'Follow-up Notes',
                hintText:
                    'e.g. Visited household, parent promised to visit health center',
              ),
              maxLines: 3,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await ref.read(dataRepositoryProvider).markDefaulterFollowUpDone(
                    childId: d.child.id,
                    scheduleId: d.missedSchedule.id,
                    notes: notesController.text.trim(),
                  );
              ref.invalidate(defaultersProvider(user.barangayId));
              ref.invalidate(defaultersProvider(null));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Follow-up recorded successfully'),
                    backgroundColor: AppColors.success,
                  ),
                );
              }
            },
            child: const Text('Save Follow-up'),
          ),
        ],
      ),
    );
  }

  Future<void> _showBroadcastDialog(List<DefaulterEntry> list) async {
    final contactable = list
        .where((d) =>
            d.child.contactNumber != null &&
            d.child.contactNumber!.trim().isNotEmpty)
        .toList();

    if (!mounted) return;
    if (contactable.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No defaulters have a contact number registered.'),
          backgroundColor: AppColors.warning,
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: const Row(
          children: [
            Icon(Icons.campaign_outlined, color: AppColors.primary),
            SizedBox(width: 10),
            Text('Broadcast Reminders'),
          ],
        ),
        content: Text(
          'Send reminders to ${contactable.length} families?\n\n'
          '${list.length - contactable.length} children lack phone numbers; arrange home visits.',
          style: const TextStyle(fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            icon: const Icon(Icons.send, size: 16),
            label: Text('Remind ${contactable.length} families'),
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isBroadcasting = true);
    int successCount = 0;
    int failedCount = 0;

    for (final d in contactable) {
      final ok = await SmsService().sendVaccineReminder(
        phoneNumber: d.child.contactNumber!.trim(),
        childName: d.child.fullName,
        vaccineName: d.missedSchedule.vaccineName ?? '',
        daysOverdue: d.daysOverdue,
      );
      if (ok) {
        successCount++;
        if (d.child.parentId != null && d.child.parentId!.isNotEmpty) {
          await ref.read(dataRepositoryProvider).createNotification(
            userId: d.child.parentId!,
            childId: d.child.id,
            title: 'Overdue Alert: ${d.child.fullName}',
            message:
                '${d.missedSchedule.vaccineName ?? "Vaccine"} is ${d.daysOverdue} days overdue. Please visit Barangay Puyat Health Center.',
            type: NotificationType.overdue,
          );
        }
      } else {
        failedCount++;
      }
    }

    if (!mounted) return;
    setState(() => _isBroadcasting = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Sent $successCount reminders'
          '${failedCount > 0 ? " ($failedCount failed)" : ""}',
        ),
        backgroundColor: successCount > 0 ? AppColors.success : AppColors.error,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authStateProvider).value;
    if (user == null) return const LoadingView();

    final defaulters = ref.watch(defaultersProvider(user.barangayId));
    return ShellTabPage(
      header: PageHeaderBar(
        title: 'Defaulters',
        actions: [
          FilledButton.tonalIcon(
            onPressed: _isBroadcasting
                ? null
                : () {
                    final currentList = defaulters.value ?? [];
                    if (currentList.isNotEmpty) {
                      _showBroadcastDialog(currentList);
                    }
                  },
            icon: _isBroadcasting
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.campaign_outlined, size: 18),
            label: const Text('Broadcast SMS'),
          ),
        ],
      ),
      body: defaulters.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: e.toString()),
        data: (list) {
          if (list.isEmpty) {
            return const EmptyState(
              message: 'No defaulters. All up to date! 🎉',
            );
          }

          final query = _searchController.text.trim().toLowerCase();
          final filtered = list.where((d) {
            if (_urgentOnly && d.daysOverdue < 30) return false;
            if (query.isNotEmpty) {
              final nameMatch = d.child.fullName.toLowerCase().contains(query);
              final vacMatch = (d.missedSchedule.vaccineName ?? '')
                  .toLowerCase()
                  .contains(query);
              final purokMatch =
                  (d.child.purokName ?? '').toLowerCase().contains(query);
              if (!nameMatch && !vacMatch && !purokMatch) return false;
            }
            return true;
          }).toList();

          final urgentCount = list.where((d) => d.daysOverdue >= 30).length;
          final contactableCount = list
              .where((d) =>
                  d.child.contactNumber != null &&
                  d.child.contactNumber!.trim().isNotEmpty)
              .length;

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                    child: TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: 'Search residents, vaccines, puroks...',
                        prefixIcon: const Icon(Icons.search, size: 20),
                        suffixIcon: query.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear, size: 18),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() {});
                                },
                              )
                            : null,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                            color: Theme.of(context).colorScheme.outlineVariant,
                          ),
                        ),
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        FilterChip(
                          label: Text('All (${list.length})'),
                          selected: !_urgentOnly,
                          onSelected: (selected) {
                            if (selected) setState(() => _urgentOnly = false);
                          },
                        ),
                        const SizedBox(width: 8),
                        FilterChip(
                          label: Text('Urgent >30d ($urgentCount)'),
                          selected: _urgentOnly,
                          selectedColor: AppColors.errorLight,
                          labelStyle: TextStyle(
                            color: _urgentOnly ? AppColors.error : null,
                            fontWeight: _urgentOnly ? FontWeight.bold : null,
                          ),
                          onSelected: (selected) {
                            setState(() => _urgentOnly = selected);
                          },
                        ),
                        const Spacer(),
                        Text(
                          '$contactableCount phone${contactableCount == 1 ? "" : "s"}',
                          style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Expanded(
                    child: filtered.isEmpty
                        ? const EmptyState(message: 'No matching defaulters found.')
                        : ListView.builder(
                            padding: const EdgeInsets.only(bottom: 24, top: 4),
                            itemCount: filtered.length,
                            itemBuilder: (_, i) {
                              final d = filtered[i];
                              return _DefaulterActionCard(
                                d: d,
                                onSms: () => _sendSingleSms(context, d),
                                onFollowUp: () => _recordFollowUp(
                                  context,
                                  ref,
                                  d,
                                  user,
                                ),
                                onRecord: () => context.push(
                                  '/bhw/record-vaccination?childId=${d.child.id}&vaccineId=${d.missedSchedule.vaccineId}',
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _DefaulterActionCard extends StatelessWidget {
  const _DefaulterActionCard({
    required this.d,
    required this.onSms,
    required this.onFollowUp,
    required this.onRecord,
  });

  final DefaulterEntry d;
  final VoidCallback onSms;
  final VoidCallback onFollowUp;
  final VoidCallback onRecord;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasPhone = d.child.contactNumber != null &&
        d.child.contactNumber!.trim().isNotEmpty;
    final isUrgent = d.daysOverdue >= 30;
    final accentColor = isUrgent ? AppColors.error : AppColors.warning;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: accentColor.withValues(alpha: 0.35),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: accentColor.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => context.push('/bhw/child/${d.child.id}'),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: accentColor.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Center(
                        child: Text(
                          d.child.fullName.isNotEmpty
                              ? d.child.fullName[0].toUpperCase()
                              : 'D',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: accentColor,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            d.child.fullName,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Icon(
                                Icons.location_on_outlined,
                                size: 13,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 3),
                              Expanded(
                                child: Text(
                                  '${d.child.purokName != null ? "${d.child.purokName}, " : ""}${d.child.barangayName ?? ""}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${d.daysOverdue}d Overdue',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: accentColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest
                        .withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.vaccines_outlined,
                        size: 16,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Missed: ${d.missedSchedule.vaccineName ?? "Vaccine"}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        'Due ${DateFormat.MMMd().format(d.missedSchedule.scheduledDate)}',
                        style: TextStyle(
                          fontSize: 12,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      Icons.phone_outlined,
                      size: 13,
                      color: hasPhone
                          ? theme.colorScheme.onSurfaceVariant
                          : AppColors.error,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      hasPhone
                          ? d.child.contactNumber!
                          : 'No phone number on record',
                      style: TextStyle(
                        fontSize: 12,
                        color: hasPhone
                          ? theme.colorScheme.onSurfaceVariant
                          : AppColors.error,
                      ),
                    ),
                    const Spacer(),
                    if (d.followUpDone)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.successLight,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.check,
                              size: 12,
                              color: AppColors.success,
                            ),
                            SizedBox(width: 3),
                            Text(
                              'Followed up',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.success,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                const Divider(height: 1),
                const SizedBox(height: 8),
                Row(
                  children: [
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 32),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                      icon: const Icon(Icons.sms_outlined, size: 14),
                      label: const Text('SMS'),
                      onPressed: onSms,
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 32),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                      icon: const Icon(
                        Icons.assignment_turned_in_outlined,
                        size: 14,
                      ),
                      label: const Text('Follow-up'),
                      onPressed: onFollowUp,
                    ),
                    const Spacer(),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 32),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        backgroundColor: AppColors.success,
                        visualDensity: VisualDensity.compact,
                      ),
                      icon: const Icon(Icons.vaccines_outlined, size: 14),
                      label: const Text('Record'),
                      onPressed: onRecord,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class BhwReportsScreen extends ConsumerWidget {
  const BhwReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).value;
    final stats = ref.watch(coverageStatsProvider);
    final children = ref.watch(
      childrenProvider(ChildFilter(barangayId: LocationData.defaultBarangayId)),
    ).value;
    final defaulters = ref.watch(defaultersProvider(LocationData.defaultBarangayId)).value;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Reports'),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf_rounded),
            tooltip: 'Export Modern PDF',
            onPressed: () {
              PdfReportGenerator.exportPuyatImmunizationReport(
                context,
                stats: stats.value,
                children: children,
                defaulters: defaulters,
                generatedByName: user?.fullName,
              );
            },
          ),
        ],
      ),
      body: stats.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: e.toString()),
        data: (s) => ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            // Executive Header Card
            Container(
              margin: const EdgeInsets.all(AppSpacing.pageHorizontal),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: AppColors.heroGradient,
                borderRadius: BorderRadius.circular(AppRadius.xl),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: const Text(
                          'BARANGAY PUYAT HEALTH STATION',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                      const Spacer(),
                      const Icon(
                        Icons.verified_rounded,
                        color: Colors.white70,
                        size: 16,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Monthly Immunization & Catchment Surveillance',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Municipality of Carmen · 7 Puroks Official Catchment',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),

            const SectionHeader(
              title: 'Immunization Summary',
              subtitle: 'Barangay Puyat',
            ),
            StatRow(
              label: 'Total Registered Children',
              value: '${s.totalChildren}',
            ),
            const AppDivider(),
            StatRow(
              label: 'Fully Immunized Children (FIC)',
              value:
                  '${s.completed} (${s.coveragePercent.toStringAsFixed(1)}%)',
              valueColor: AppColors.success,
            ),
            const AppDivider(),
            StatRow(
              label: 'Due Vaccinations',
              value: '${s.due}',
              valueColor: AppColors.warning,
            ),
            const AppDivider(),
            StatRow(
              label: 'Overdue / Defaulters',
              value: '${s.overdue}',
              valueColor: AppColors.error,
            ),
            const AppDivider(),
            StatRow(
              label: 'National DOH FIC Target',
              value: '95.0%',
              valueColor: AppColors.primary,
            ),

            const SizedBox(height: 12),
            const SectionHeader(
              title: 'Official Executive Export',
              subtitle:
                  'Modern high-resolution PDF format with official credentials',
            ),

            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.pageHorizontal,
                vertical: 8,
              ),
              child: FilledButton.icon(
                icon: const Icon(Icons.picture_as_pdf_rounded, size: 20),
                label: const Text(
                  'Export Modern PDF Report',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  minimumSize: const Size(double.infinity, 52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                  ),
                ),
                onPressed: () {
                  PdfReportGenerator.exportPuyatImmunizationReport(
                    context,
                    stats: s,
                    children: children,
                    defaulters: defaulters,
                    generatedByName: user?.fullName,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SyncStatusScreen extends ConsumerWidget {
  const SyncStatusScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final syncService = ref.read(syncServiceProvider);
    ref.watch(syncStatusProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Sync Status')),
      body: FutureBuilder(
        future: Future.wait([
          syncService.isOnline,
          syncService.pendingCount,
          syncService.getLastSyncTime(),
          syncService.getFailedItems(),
        ]),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const LoadingView();
          final online = snapshot.data![0] as bool;
          final pending = snapshot.data![1] as int;
          final lastSync = snapshot.data![2] as DateTime?;
          final failed = snapshot.data![3] as List;

          return ListView(
            children: [
              ListRow(
                title: 'Connection',
                subtitle: online ? 'Online' : 'Offline',
                leading: Icon(
                  online ? Icons.wifi : Icons.wifi_off,
                  color: online ? AppColors.success : AppColors.error,
                ),
                showDivider: true,
              ),
              ListRow(
                title: 'Pending Records',
                subtitle: '$pending',
                showDivider: true,
              ),
              ListRow(
                title: 'Last Sync',
                subtitle: lastSync != null
                    ? DateFormat('MMM d, yyyy h:mm a').format(lastSync)
                    : 'Never',
                showDivider: true,
              ),
              if (failed.isNotEmpty) ...[
                const SectionHeader(title: 'Failed Sync Records'),
                ...failed.map(
                  (f) => ListRow(
                    title: f['table_name'] as String,
                    subtitle: f['record_id'] as String,
                  ),
                ),
              ],
              Padding(
                padding: const EdgeInsets.all(20),
                child: PrimaryButton(
                  label: 'Sync Now',
                  onPressed: () async {
                    final ok = await syncService.syncNow();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            ok
                                ? 'Sync complete'
                                : 'Sync failed - check connection',
                          ),
                        ),
                      );
                      ref.invalidate(syncStatusProvider);
                    }
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class BhwProfileScreen extends ConsumerWidget {
  const BhwProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).value;
    if (user == null) return const LoadingView();

    return ShellTabPage(
      header: const PageHeaderBar(title: 'Profile'),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              ProfileBanner(
                name: user.fullName,
                role: 'Barangay Health Worker',
                roleIcon: Icons.health_and_safety,
                subtitle:
                    '${user.barangayName ?? "Barangay"} · ${user.purokName ?? "Purok"}',
                infoItems: [
                  ProfileInfoItem(
                    label: 'Contact Number',
                    value: user.contactNumber != null &&
                            user.contactNumber!.isNotEmpty
                        ? user.contactNumber!
                        : 'No phone registered',
                    icon: Icons.phone_outlined,
                  ),
                  ProfileInfoItem(
                    label: 'Assigned Barangay',
                    value: user.barangayName ?? 'Not assigned',
                    icon: Icons.location_city_outlined,
                  ),
                  ProfileInfoItem(
                    label: 'Assigned Purok',
                    value: user.purokName ?? 'Not assigned',
                    icon: Icons.map_outlined,
                  ),
                ],
              ),
              const SectionHeader(title: 'Appearance'),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: ThemeModeSelector(showTitle: false),
              ),
              const SizedBox(height: 12),
              const SectionHeader(title: 'Account & Security'),
              SettingsGroupCard(
                children: [
                  QuickActionRow(
                    icon: Icons.edit_outlined,
                    label: 'Edit Profile',
                    subtitle:
                        'Update full name, phone number, and jurisdiction',
                    onTap: () => showEditProfileSheet(context, ref, user),
                  ),
                  const Divider(height: 1, indent: 56),
                  QuickActionRow(
                    icon: Icons.lock_outline,
                    label: 'Change Password',
                    subtitle: 'Update your login credentials',
                    onTap: () => showChangePasswordDialog(context, ref),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const SectionHeader(title: 'Clinical Field Tools'),
              SettingsGroupCard(
                children: [
                  QuickActionRow(
                    icon: Icons.cloud_sync_outlined,
                    color: AppColors.info,
                    label: 'Offline Sync Status',
                    subtitle:
                        'Review pending updates & sync with central database',
                    onTap: () => context.push('/bhw/sync'),
                  ),
                  const Divider(height: 1, indent: 56),
                  QuickActionRow(
                    icon: Icons.assessment_outlined,
                    color: AppColors.primary,
                    label: 'Barangay Reports',
                    subtitle: 'Coverage & reports',
                    onTap: () => context.push('/bhw/reports'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SettingsGroupCard(
                children: [
                  QuickActionRow(
                    icon: Icons.logout,
                    color: AppColors.error,
                    label: 'Log Out',
                    subtitle: 'Sign out',
                    onTap: () async {
                      await ref.read(authStateProvider.notifier).logout();
                      if (context.mounted) context.go('/login');
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class BhwRecordsTabScreen extends ConsumerWidget {
  const BhwRecordsTabScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ShellTabPage(
      header: const PageHeaderBar(title: 'Records'),
      body: ListView(
        children: [
          QuickActionRow(
            icon: Icons.vaccines_outlined,
            label: 'Record Vaccination',
            onTap: () => context.push('/bhw/record-vaccination'),
          ),
          const AppDivider(),
          QuickActionRow(
            icon: Icons.edit_note_outlined,
            label: 'Update Record',
            onTap: () => context.push('/bhw/search'),
          ),
          const AppDivider(),
          QuickActionRow(
            icon: Icons.assessment_outlined,
            label: 'Reports',
            onTap: () => context.push('/bhw/reports'),
          ),
          const AppDivider(),
          QuickActionRow(
            icon: Icons.sync,
            label: 'Sync Status',
            onTap: () => context.push('/bhw/sync'),
          ),
        ],
      ),
    );
  }
}

class BhwChildDetailsScreen extends ConsumerWidget {
  const BhwChildDetailsScreen({super.key, required this.childId});

  final String childId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final childAsync = ref.watch(childProvider(childId));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Child Record'),
        actions: [
          childAsync.maybeWhen(
            data: (child) => child != null
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit_outlined),
                        tooltip: 'Edit Child Details',
                        onPressed: () =>
                            showEditChildSheet(context, ref, child),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.delete_outline,
                          color: AppColors.error,
                        ),
                        tooltip: 'Delete Child Record',
                        onPressed: () => showDeleteChildConfirmation(
                          context,
                          ref,
                          child,
                          onDeleted: () => Navigator.pop(context),
                        ),
                      ),
                    ],
                  )
                : const SizedBox.shrink(),
            orElse: () => const SizedBox.shrink(),
          ),
        ],
      ),
      body: childAsync.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: e.toString()),
        data: (child) {
          if (child == null) {
            return const EmptyState(message: 'Child not found');
          }
          return Column(
            children: [
              Expanded(
                child: ChildDetailsBody(
                  child: child,
                  childId: childId,
                  showActions: false,
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      PrimaryButton(
                        label: 'Record Vaccination',
                        onPressed: () => context.push(
                          '/bhw/record-vaccination?childId=$childId',
                        ),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: () => context.push('/bhw/update/$childId'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(double.infinity, 52),
                        ),
                        child: const Text('Update Record'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

// =============================================================================
// BHW COMMUNITY SERVICE REQUESTS TRIAGE COMPONENTS
// =============================================================================

class _BhwCommunityRequestsTriageSection extends ConsumerWidget {
  const _BhwCommunityRequestsTriageSection({
    required this.currentStaffName,
  });

  final String currentStaffName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final requestsAsync = ref.watch(
      serviceRequestsProvider(const ServiceRequestFilter()),
    );

    return requestsAsync.when(
      data: (requests) {
        final pending = requests
            .where(
              (r) =>
                  r.status == RequestStatus.submitted ||
                  r.status == RequestStatus.processing,
            )
            .toList();

        if (pending.isEmpty) return const SizedBox.shrink();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeader(
              title: 'Requests',
              actionLabel: 'View all (${pending.length})',
              onAction: () => _showAllRequestsTriageSheet(
                context,
                ref,
                currentStaffName,
              ),
            ),
            ...pending.take(2).map(
                    (req) => _BhwRequestTriageCard(
                      request: req,
                      currentStaffName: currentStaffName,
                    ),
                  ),
          ],
        );
      },
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
    );
  }
}

class _BhwRequestTriageCard extends ConsumerStatefulWidget {
  const _BhwRequestTriageCard({
    required this.request,
    required this.currentStaffName,
  });

  final ServiceRequest request;
  final String currentStaffName;

  @override
  ConsumerState<_BhwRequestTriageCard> createState() =>
      _BhwRequestTriageCardState();
}

class _BhwRequestTriageCardState extends ConsumerState<_BhwRequestTriageCard> {
  bool _isProcessing = false;

  IconData _iconForType(ServiceRequestType type) {
    switch (type) {
      case ServiceRequestType.vaccineCertificate:
        return Icons.verified_user_outlined;
      case ServiceRequestType.clinicAppointment:
        return Icons.medical_services_outlined;
      case ServiceRequestType.homeVisit:
        return Icons.home_repair_service_outlined;
      case ServiceRequestType.supplyMedicine:
        return Icons.medication_outlined;
      case ServiceRequestType.recordCorrection:
        return Icons.edit_document;
      case ServiceRequestType.generalInquiry:
        return Icons.help_outline;
    }
  }

  Future<void> _quickAdvanceStatus() async {
    final nextStatus = widget.request.status == RequestStatus.submitted
        ? RequestStatus.processing
        : RequestStatus.ready;

    final note = nextStatus == RequestStatus.processing
        ? 'Assigned to ${widget.currentStaffName}. Processing records.'
        : 'Certificate / Request prepared and ready for pickup at Barangay Puyat Health Station.';

    setState(() => _isProcessing = true);
    try {
      await ref.read(dataRepositoryProvider).updateServiceRequestStatus(
            requestId: widget.request.id,
            newStatus: nextStatus,
            staffNotes: note,
            assignedStaffName: widget.currentStaffName,
          );
      ref.invalidate(serviceRequestsProvider);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Request updated to ${nextStatus.label}. Resident has been notified.',
            ),
            backgroundColor: AppColors.success,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update status: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final req = widget.request;

    return Container(
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.pageHorizontal,
        vertical: 6,
      ),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF132238) : Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: req.status == RequestStatus.submitted
              ? AppColors.info.withValues(alpha: 0.5)
              : (isDark
                  ? const Color(0xFF263C5D)
                  : AppColors.primaryMuted.withValues(alpha: 0.8)),
          width: req.status == RequestStatus.submitted ? 1.5 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  _iconForType(req.type),
                  color: AppColors.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      req.type.label,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Ref: ${req.referenceNumber} · ${DateFormat('MMM d, h:mm a').format(req.submissionDate)}',
                      style: TextStyle(
                        fontSize: 11,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              RequestStatusBadge(status: req.status),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(Icons.person, size: 14, color: AppColors.primary),
              const SizedBox(width: 4),
              Text(
                '${req.residentName} (${req.purokName ?? "Purok"})',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              if (req.contactNumber != null && req.contactNumber!.isNotEmpty) ...[
                InkWell(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: req.contactNumber!));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Contact copied: ${req.contactNumber}'),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.phone,
                          size: 11,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          req.contactNumber!,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (req.childName != null && req.childName!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(
                  Icons.child_care,
                  size: 14,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 4),
                Text(
                  'Child: ${req.childName}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF162840)
                  : theme.colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              req.notes,
              style: const TextStyle(fontSize: 12),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (req.status == RequestStatus.submitted) ...[
                Expanded(
                  child: PrimaryButton(
                    label: 'Start Processing',
                    isLoading: _isProcessing,
                    onPressed: _quickAdvanceStatus,
                  ),
                ),
                const SizedBox(width: 8),
              ] else if (req.status == RequestStatus.processing) ...[
                Expanded(
                  child: PrimaryButton(
                    label: 'Mark Ready',
                    isLoading: _isProcessing,
                    onPressed: _quickAdvanceStatus,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: SecondaryButton(
                  label: 'Triage / Update',
                  onPressed: () => _showUpdateRequestSheet(
                    context,
                    ref,
                    req,
                    widget.currentStaffName,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

void _showUpdateRequestSheet(
  BuildContext context,
  WidgetRef ref,
  ServiceRequest req,
  String currentStaffName,
) {
  showModalBottomSheet(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _BhwUpdateRequestSheet(
      request: req,
      currentStaffName: currentStaffName,
    ),
  );
}

class _BhwUpdateRequestSheet extends ConsumerStatefulWidget {
  const _BhwUpdateRequestSheet({
    required this.request,
    required this.currentStaffName,
  });

  final ServiceRequest request;
  final String currentStaffName;

  @override
  ConsumerState<_BhwUpdateRequestSheet> createState() =>
      _BhwUpdateRequestSheetState();
}

class _BhwUpdateRequestSheetState
    extends ConsumerState<_BhwUpdateRequestSheet> {
  late RequestStatus _status;
  late final TextEditingController _staffNotesController;
  late final TextEditingController _rejectionReasonController;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _status = widget.request.status;
    _staffNotesController =
        TextEditingController(text: widget.request.staffNotes ?? '');
    _rejectionReasonController =
        TextEditingController(text: widget.request.rejectionReason ?? '');
  }

  @override
  void dispose() {
    _staffNotesController.dispose();
    _rejectionReasonController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _isSaving = true);
    try {
      await ref.read(dataRepositoryProvider).updateServiceRequestStatus(
            requestId: widget.request.id,
            newStatus: _status,
            staffNotes: _staffNotesController.text.trim(),
            rejectionReason: _status == RequestStatus.rejected
                ? _rejectionReasonController.text.trim()
                : null,
            assignedStaffName: widget.currentStaffName,
          );
      ref.invalidate(serviceRequestsProvider);

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Request updated to ${_status.label} and resident notified.',
            ),
            backgroundColor: AppColors.success,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadius.xxl),
        ),
      ),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.pageHorizontal),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Triage Service Request',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Ref: ${widget.request.referenceNumber}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Text(
                'UPDATE STATUS',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: RequestStatus.values.map((s) {
                  final selected = _status == s;
                  return ChoiceChip(
                    label: Text(s.label),
                    selected: selected,
                    selectedColor: isDark
                        ? AppColors.primary.withValues(alpha: 0.35)
                        : AppColors.primaryLight,
                    onSelected: (_) => setState(() => _status = s),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              const Text(
                'STAFF NOTES / INSTRUCTIONS FOR RESIDENT',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _staffNotesController,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText:
                      'e.g. Stamped immunization record ready. Please present baby booklet upon pickup.',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  contentPadding: const EdgeInsets.all(12),
                ),
              ),
              if (_status == RequestStatus.rejected) ...[
                const SizedBox(height: 16),
                const Text(
                  'REASON FOR REJECTION / ATTENTION',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                    color: AppColors.error,
                  ),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _rejectionReasonController,
                  maxLines: 2,
                  decoration: InputDecoration(
                    hintText:
                        'e.g. Incomplete records, please bring child to Health Station.',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    contentPadding: const EdgeInsets.all(12),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              PrimaryButton(
                label: 'Save & Notify Resident',
                isLoading: _isSaving,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

void _showAllRequestsTriageSheet(
  BuildContext context,
  WidgetRef ref,
  String currentStaffName,
) {
  showModalBottomSheet(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _AllRequestsTriageSheetContent(
      currentStaffName: currentStaffName,
    ),
  );
}

class _AllRequestsTriageSheetContent extends ConsumerStatefulWidget {
  const _AllRequestsTriageSheetContent({
    required this.currentStaffName,
  });

  final String currentStaffName;

  @override
  ConsumerState<_AllRequestsTriageSheetContent> createState() =>
      _AllRequestsTriageSheetContentState();
}

class _AllRequestsTriageSheetContentState
    extends ConsumerState<_AllRequestsTriageSheetContent> {
  RequestStatus? _statusFilter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final requestsAsync = ref.watch(
      serviceRequestsProvider(const ServiceRequestFilter()),
    );

    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadius.xxl),
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Column(
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.outlineVariant,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Community Service Requests',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        FilterChip(
                          label: const Text('All'),
                          selected: _statusFilter == null,
                          onSelected: (_) =>
                              setState(() => _statusFilter = null),
                        ),
                        const SizedBox(width: 6),
                        ...RequestStatus.values.map(
                          (s) => Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: FilterChip(
                              label: Text(s.label),
                              selected: _statusFilter == s,
                              onSelected: (_) => setState(
                                () => _statusFilter =
                                    _statusFilter == s ? null : s,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: requestsAsync.when(
                loading: () => const LoadingView(),
                error: (e, _) => ErrorView(message: e.toString()),
                data: (list) {
                  final filtered = _statusFilter == null
                      ? list
                      : list.where((r) => r.status == _statusFilter).toList();

                  if (filtered.isEmpty) {
                    return const Center(
                      child: Text('No requests match the selected filter.'),
                    );
                  }

                  return ListView.builder(
                    itemCount: filtered.length,
                    itemBuilder: (ctx, i) => _BhwRequestTriageCard(
                      request: filtered[i],
                      currentStaffName: widget.currentStaffName,
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
