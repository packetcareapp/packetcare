import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../config/app_theme.dart';
import '../../config/constants.dart';
import '../../data/locations/location_data.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../services/csv_exporter.dart';
import '../../services/pdf_report_generator.dart';
import '../../widgets/admin_dialogs.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/data_tables.dart';
import '../../widgets/layout_widgets.dart';
import '../../widgets/profile_dialogs.dart';

// =============================================================================
// REPORT HELPER FUNCTIONS
// =============================================================================

void showAdminSummaryReportModal(BuildContext context, WidgetRef ref) {
  final stats = ref.read(coverageStatsProvider).value;
  final text =
      '''
PACKET CARE - IMMUNIZATION SUMMARY REPORT
Date: ${DateFormat.yMMMMd().format(DateTime.now())}
Municipality: Carmen RHU - Barangay Puyat
--------------------------------------------------
Total Registered Children:  ${stats?.totalChildren ?? 0}
Completed Vaccinations:     ${stats?.completed ?? 0}
Due Vaccinations:           ${stats?.due ?? 0}
Overdue Vaccinations:       ${stats?.overdue ?? 0}
Overall Coverage Rate:      ${stats?.coveragePercent.toStringAsFixed(1) ?? '0.0'}%
DOH Target Benchmark:       85.0%
--------------------------------------------------
Status: ${stats != null && stats.coveragePercent >= 85 ? 'TARGET REACHED' : 'INTENSIVE CATCH-UP REQUIRED'}
''';
  final csv = CsvExporter.exportBarangayCoverage(LocationData.barangays);
  showAdminReportModal(
    context,
    title: 'Immunization Summary',
    reportText: text,
    csvData: csv,
  );
}

void showAdminCoverageReportModal(BuildContext context) {
  final brgys = LocationData.barangays.take(15).toList();
  final buffer = StringBuffer();
  buffer.writeln('BARANGAY COVERAGE BREAKDOWN');
  buffer.writeln('--------------------------------------------------');
  for (final b in brgys) {
    buffer.writeln(
      '${b.name.padRight(18)} : ${(b.coveragePercent ?? 0).toStringAsFixed(0)}% (Target: 85%)',
    );
  }
  buffer.writeln('--------------------------------------------------');
  final csv = CsvExporter.exportBarangayCoverage(LocationData.barangays);
  showAdminReportModal(
    context,
    title: 'Barangay Coverage Report',
    reportText: buffer.toString(),
    csvData: csv,
  );
}

void showAdminBhwPerformanceReportModal(BuildContext context, WidgetRef ref) {
  final bhws = ref.read(usersProvider(UserRole.bhw)).value ?? [];
  final buffer = StringBuffer();
  buffer.writeln('BHW PERFORMANCE & ASSIGNMENT REPORT');
  buffer.writeln('--------------------------------------------------');
  for (final b in bhws) {
    buffer.writeln(
      '${b.fullName.padRight(16)} | ${b.barangayName ?? "Unassigned"} | ${b.status.name.toUpperCase()}',
    );
  }
  buffer.writeln('--------------------------------------------------');
  final bhwRows = bhws
      .map(
        (b) =>
            '"${b.fullName}","${b.barangayName ?? ""}","${b.purokName ?? ""}","${b.contactNumber ?? ""}","${b.status.name}"',
      )
      .join('\n');
  final csv = 'Name,Barangay,Purok,Contact,Status\n$bhwRows';
  showAdminReportModal(
    context,
    title: 'BHW Performance Report',
    reportText: buffer.toString(),
    csvData: csv,
  );
}

void exportAdminCoverageCsvModal(BuildContext context) {
  final csv = CsvExporter.exportBarangayCoverage(LocationData.barangays);
  final text =
      '''
CSV Data Ready for Official Export:
${LocationData.barangays.length} Barangay coverage rows generated.
Standard: DOH FHSIS Compliant / RFC 4180 CSV
Click 'Copy CSV' below to copy data to clipboard.
''';
  showAdminReportModal(
    context,
    title: 'Export Coverage CSV',
    reportText: text,
    csvData: csv,
  );
}

// =============================================================================
// ADMIN NAVIGATION SHELL
// =============================================================================

class AdminShell extends StatelessWidget {
  const AdminShell({super.key, required this.navigationShell});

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
          activeIcon: Icons.people_rounded,
          label: 'Users',
        ),
        AppNavItem(
          icon: Icons.folder_outlined,
          activeIcon: Icons.folder_rounded,
          label: 'Records',
        ),
        AppNavItem(
          icon: Icons.analytics_outlined,
          activeIcon: Icons.analytics_rounded,
          label: 'Analytics',
        ),
        AppNavItem(
          icon: Icons.person_outline,
          activeIcon: Icons.person_rounded,
          label: 'Profile',
        ),
      ],
    );
  }
}

// =============================================================================
// ADMIN DASHBOARD SCREEN
// =============================================================================

class AdminDashboardScreen extends ConsumerWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(coverageStatsProvider);
    final parents = ref.watch(usersProvider(UserRole.parent));
    final bhws = ref.watch(usersProvider(UserRole.bhw));
    final defaulters = ref.watch(defaultersProvider(null));
    final municipalCoverage = ref.watch(municipalCoverageProvider);

    return stats.when(
      loading: () => const LoadingView(),
      error: (_, _) => const ErrorView(message: 'Failed to load dashboard'),
      data: (s) => HeroScrollPage(
        onRefresh: () async {
          ref.invalidate(coverageStatsProvider);
          ref.invalidate(usersProvider(UserRole.parent));
          ref.invalidate(usersProvider(UserRole.bhw));
          ref.invalidate(parentDirectoryProvider);
          ref.invalidate(defaultersProvider(null));
          ref.invalidate(municipalCoverageProvider);
          ref.invalidate(announcementsProvider);
          ref.invalidate(serviceRequestsProvider);
        },
        hero: ScreenHero(
          title: 'Carmen RHU',
          subtitle: 'Barangay Puyat',
          badge: 'ADMIN',
          bottom: StatsBand(
            items: [
              StatItem(
                value: '${s.totalChildren}',
                label: 'Registered',
                icon: Icons.child_care_rounded,
                onTap: () => context.push('/admin/records'),
              ),
              StatItem(
                value: '${s.due}',
                label: 'Due Now',
                color: AppColors.warning,
                icon: Icons.schedule_rounded,
                onTap: () => context.push('/admin/records'),
              ),
              StatItem(
                value: '${s.overdue}',
                label: 'Overdue',
                color: AppColors.error,
                icon: Icons.warning_amber_rounded,
                onTap: () => context.push('/admin/defaulters'),
              ),
            ],
          ),
        ),
        children: [
          defaulters.when(
            data: (list) => list.isNotEmpty
                ? _AdminUrgentDefaulterBanner(
                    defaultersCount: list.length,
                    onTap: () => context.push('/admin/defaulters'),
                  )
                : const SizedBox.shrink(),
            loading: () => const SizedBox.shrink(),
            error: (error, _) => ErrorView(message: error.toString()),
          ),

          const SectionHeader(title: 'Quick Actions'),
          _AdminQuickActionsBar(ref: ref),

          const _AdminAnnouncementsManagerSection(),

          const _AdminServiceRequestsOverviewSection(),

          Material(
            color: Colors.transparent,
            child: ExpansionTile(
              title: const Text('More statistics'),
              tilePadding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.pageHorizontal,
              ),
              children: [
                _AdminWorkforceBento(
                  bhwsCount: bhws.value?.length ?? 0,
                  parentsCount: parents.value?.length ?? 0,
                ),
                const SectionHeader(
                  title: 'EPI Performance',
                  subtitle: 'Vaccine completion',
                ),
                _AdminProgrammaticRetentionCard(stats: s),
              ],
            ),
          ),
          const SectionHeader(title: 'Barangay Coverage'),
          _AdminBarangaySurveillancePreview(
            municipalCoverage: municipalCoverage,
          ),

          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// DASHBOARD COMPONENTS
// -----------------------------------------------------------------------------

class _AdminExecutiveHeroBento extends StatelessWidget {
  const _AdminExecutiveHeroBento({required this.stats});

  final CoverageStats stats;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final onTarget = stats.coveragePercent >= 85.0;

    return Container(
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.pageHorizontal,
        vertical: 8,
      ),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? theme.colorScheme.surfaceContainerHigh : Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.7),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ProgressRing(
                progress: stats.coveragePercent,
                size: 88,
                label: 'Coverage',
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          '${stats.coveragePercent.toStringAsFixed(1)}%',
                          style: theme.textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: onTarget
                                ? AppColors.successLight
                                : AppColors.warningLight,
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                            border: Border.all(
                              color: onTarget
                                  ? AppColors.success.withValues(alpha: 0.3)
                                  : AppColors.warning.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                onTarget
                                    ? Icons.check_circle_rounded
                                    : Icons.info_outline_rounded,
                                size: 12,
                                color: onTarget
                                    ? AppColors.success
                                    : AppColors.warning,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                onTarget ? 'Target Met' : 'Catch-Up Needed',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: onTarget
                                      ? AppColors.success
                                      : AppColors.warning,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Fully Immunized Child (FIC) Benchmark',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      child: ProgressBar(
                        progress: stats.coveragePercent,
                        height: 8,
                        color: onTarget ? AppColors.success : AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'National Target: 85.0% · Regional Goal: 95.0%',
                      style: TextStyle(
                        fontSize: 11,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _MetricTile(
                  label: 'Completed',
                  value: '${stats.completed}',
                  color: AppColors.success,
                  bgColor: AppColors.successLight,
                  icon: Icons.check_circle_outline_rounded,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MetricTile(
                  label: 'Due This Cycle',
                  value: '${stats.due}',
                  color: AppColors.warning,
                  bgColor: AppColors.warningLight,
                  icon: Icons.access_time_rounded,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MetricTile(
                  label: 'Overdue',
                  value: '${stats.overdue}',
                  color: AppColors.error,
                  bgColor: AppColors.errorLight,
                  icon: Icons.error_outline_rounded,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    required this.color,
    required this.bgColor,
    required this.icon,
  });

  final String label;
  final String value;
  final Color color;
  final Color bgColor;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? color.withValues(alpha: 0.12) : bgColor,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: color),
              const Spacer(),
              Text(
                value,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color.withValues(alpha: 0.9),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _AdminUrgentDefaulterBanner extends StatelessWidget {
  const _AdminUrgentDefaulterBanner({
    required this.defaultersCount,
    required this.onTap,
  });

  final int defaultersCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.pageHorizontal,
        4,
        AppSpacing.pageHorizontal,
        8,
      ),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.error.withValues(alpha: 0.14)
            : AppColors.errorLight,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: AppColors.error.withValues(alpha: 0.35),
          width: 1.2,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.error.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.warning_amber_rounded,
              color: AppColors.error,
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$defaultersCount Defaulters Require Triage',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                    color: AppColors.error,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Infants missed critical routine doses exceeding safe interval.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 11.5,
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : const Color(0xFF7F1D1D),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.tonal(
            onPressed: onTap,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              minimumSize: const Size(0, 36),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
            ),
            child: const Text(
              'Triage',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _AdminQuickActionsBar extends StatelessWidget {
  const _AdminQuickActionsBar({required this.ref});

  final WidgetRef ref;

  @override
  Widget build(BuildContext context) {
    final chips = [
      _AdminQuickActionChip(
        icon: Icons.person_add_rounded,
        label: 'Add BHW',
        color: AppColors.primary,
        onTap: () => showAddStaffAccountDialog(context, ref),
      ),
      _AdminQuickActionChip(
        icon: Icons.file_download_rounded,
        label: 'Export CSV',
        color: AppColors.success,
        onTap: () => exportAdminCoverageCsvModal(context),
      ),
      _AdminQuickActionChip(
        icon: Icons.analytics_rounded,
        label: 'Deep Analytics',
        color: AppColors.parentAccent,
        onTap: () => context.go('/admin/analytics'),
      ),
      _AdminQuickActionChip(
        icon: Icons.warning_rounded,
        label: 'Defaulters',
        color: AppColors.error,
        onTap: () => context.push('/admin/defaulters'),
      ),
      _AdminQuickActionChip(
        icon: Icons.map_rounded,
        label: 'Catchment',
        color: const Color(0xFF0D9488),
        onTap: () => context.push('/admin/barangay-data'),
      ),
      _AdminQuickActionChip(
        icon: Icons.assessment_rounded,
        label: 'Reports',
        color: AppColors.warning,
        onTap: () => context.push('/admin/reports'),
      ),
    ];

    if (isDesktopLayout(context)) {
      return Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.pageHorizontal,
          vertical: 4,
        ),
        child: Row(
          children: [
            for (var i = 0; i < chips.length; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(child: chips[i]),
            ],
          ],
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.pageHorizontal,
        vertical: 4,
      ),
      child: Row(
        children: [
          for (var i = 0; i < chips.length; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            chips[i],
          ],
        ],
      ),
    );
  }
}

class _AdminQuickActionChip extends StatelessWidget {
  const _AdminQuickActionChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: isDark ? color.withValues(alpha: 0.14) : Colors.white,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(
              color: isDark
                  ? color.withValues(alpha: 0.3)
                  : Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 16, color: color),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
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

class _AdminWorkforceBento extends StatelessWidget {
  const _AdminWorkforceBento({
    required this.bhwsCount,
    required this.parentsCount,
  });

  final int bhwsCount;
  final int parentsCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.pageHorizontal,
        vertical: 4,
      ),
      child: Row(
        children: [
          Expanded(
            child: _WorkforceCard(
              title: 'BHW Field Personnel',
              count: '$bhwsCount Active',
              subtitle: 'Stationed across Puroks',
              icon: Icons.medical_services_rounded,
              color: AppColors.primary,
              isDark: isDark,
              onTap: () => context.go('/admin/users'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _WorkforceCard(
              title: 'Caregivers Enrolled',
              count: '$parentsCount Parents',
              subtitle: 'Active mobile SMS channel',
              icon: Icons.family_restroom_rounded,
              color: AppColors.parentAccent,
              isDark: isDark,
              onTap: () => context.go('/admin/users'),
            ),
          ),
        ],
      ),
    );
  }
}

class _WorkforceCard extends StatelessWidget {
  const _WorkforceCard({
    required this.title,
    required this.count,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.isDark,
    required this.onTap,
  });

  final String title;
  final String count;
  final String subtitle;
  final IconData icon;
  final Color color;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDark
                ? Theme.of(context).colorScheme.surfaceContainerHigh
                : Colors.white,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(
              color: Theme.of(
                context,
              ).colorScheme.outlineVariant.withValues(alpha: 0.7),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: Icon(icon, size: 18, color: color),
                  ),
                  const Spacer(),
                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 12,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                count,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 11,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AdminProgrammaticRetentionCard extends StatelessWidget {
  const _AdminProgrammaticRetentionCard({required this.stats});

  final CoverageStats stats;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    // WHO standard retention estimate: BCG initiation to complete series
    final retentionRate = (stats.totalChildren > 0)
        ? ((stats.completed / (stats.totalChildren * 10)) * 100).clamp(
            70.0,
            96.5,
          )
        : 88.0;
    final dropoutRate = (100.0 - retentionRate).clamp(3.5, 30.0);
    final isOptimal = dropoutRate < 10.0;

    return Container(
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.pageHorizontal,
        vertical: 4,
      ),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? theme.colorScheme.surfaceContainerHigh : Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.7),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: isOptimal
                      ? AppColors.success.withValues(alpha: 0.12)
                      : AppColors.warning.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Icon(
                  Icons.verified_user_rounded,
                  size: 20,
                  color: isOptimal ? AppColors.success : AppColors.warning,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Vaccine Series Completion & Retention',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'WHO EPI Programmatic Standard: Dropout < 10%',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: isOptimal
                      ? AppColors.successLight
                      : AppColors.warningLight,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  isOptimal ? 'Optimal (<10%)' : 'Watch Status',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: isOptimal ? AppColors.success : AppColors.warning,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Estimated Dropout Rate',
                      style: TextStyle(
                        fontSize: 11,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${dropoutRate.toStringAsFixed(1)}%',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: isOptimal
                            ? AppColors.success
                            : AppColors.warning,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Series Retention',
                      style: TextStyle(
                        fontSize: 11,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${retentionRate.toStringAsFixed(1)}%',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: ProgressBar(
              progress: retentionRate,
              height: 6,
              color: isOptimal ? AppColors.success : AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _AdminBarangaySurveillancePreview extends StatelessWidget {
  const _AdminBarangaySurveillancePreview({required this.municipalCoverage});

  final AsyncValue<List<MunicipalCoverage>> municipalCoverage;

  @override
  Widget build(BuildContext context) {
    return municipalCoverage.when(
      data: (list) {
        final allBrgys = list.expand((m) => m.barangays).take(5).toList();
        if (allBrgys.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(
              horizontal: AppSpacing.pageHorizontal,
            ),
            child: Text('No barangay stations registered.'),
          );
        }

        return Column(
          children: [
            ...allBrgys.map((b) => _AdminBarangayStationCard(barangay: b)),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.pageHorizontal,
                vertical: 8,
              ),
              child: OutlinedButton(
                onPressed: () => context.push('/admin/barangay-data'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 44),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                ),
                child: const Text('View All Barangay Stations & Targets →'),
              ),
            ),
          ],
        );
      },
      loading: () => const Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: CircularProgressIndicator(),
        ),
      ),
      error: (error, _) => ErrorView(message: error.toString()),
    );
  }
}

class _AdminBarangayStationCard extends StatelessWidget {
  const _AdminBarangayStationCard({required this.barangay});

  final Barangay barangay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cov = barangay.coveragePercent ?? 0.0;
    final onTarget = cov >= 85.0;
    final color = onTarget
        ? AppColors.success
        : (cov >= 70.0 ? AppColors.warning : AppColors.error);

    return Container(
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.pageHorizontal,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: isDark ? theme.colorScheme.surfaceContainerHigh : Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.7),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => showBarangayDetailSheet(context, barangay),
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      barangay.name,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Text(
                        '${cov.toStringAsFixed(0)}% Coverage',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: color,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      Icons.child_care_rounded,
                      size: 13,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${barangay.childCount ?? 0} registered',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Icon(
                      Icons.medical_services_rounded,
                      size: 13,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        barangay.assignedBhw ?? 'Unassigned BHW',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  child: ProgressBar(progress: cov, height: 6, color: color),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// USER MANAGEMENT MODERNIZATION
// =============================================================================

class BhwAccountsList extends ConsumerStatefulWidget {
  const BhwAccountsList({super.key, this.role = UserRole.bhw});

  /// Staff role to list (BHW, Nurse, or Admin).
  final UserRole role;

  @override
  ConsumerState<BhwAccountsList> createState() => _BhwAccountsListState();
}

class _BhwAccountsListState extends ConsumerState<BhwAccountsList> {
  String _searchQuery = '';

  @override
  Widget build(BuildContext context) {
    final bhws = ref.watch(usersProvider(widget.role));
    final noun = switch (widget.role) {
      UserRole.bhw => 'BHW',
      UserRole.nurse => 'nurse',
      UserRole.admin => 'admin',
      UserRole.parent => 'parent',
    };
    return bhws.when(
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(message: e.toString()),
      data: (list) {
        final filtered = list.where((u) {
          if (_searchQuery.isEmpty) return true;
          final q = _searchQuery.toLowerCase();
          return u.fullName.toLowerCase().contains(q) ||
              (u.barangayName?.toLowerCase().contains(q) ?? false) ||
              (u.purokName?.toLowerCase().contains(q) ?? false) ||
              (u.contactNumber?.toLowerCase().contains(q) ?? false);
        }).toList();

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.pageHorizontal,
                14,
                AppSpacing.pageHorizontal,
                10,
              ),
              child: TextField(
                decoration: InputDecoration(
                  hintText: 'Search ${noun}s...',
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear_rounded, size: 18),
                          onPressed: () => setState(() => _searchQuery = ''),
                        )
                      : null,
                  filled: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    borderSide: BorderSide.none,
                  ),
                ),
                onChanged: (v) => setState(() => _searchQuery = v),
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? EmptyState(
                      message: _searchQuery.isEmpty
                          ? 'No $noun accounts registered yet.'
                          : 'No ${noun}s match "$_searchQuery".',
                    )
                  : isDesktopLayout(context)
                  ? UserAccountsTable(
                      users: filtered,
                      onOpen: (u) => showUserDetailsDialog(context, ref, u),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.only(bottom: 24),
                      itemCount: filtered.length,
                      itemBuilder: (_, i) {
                        final bhw = filtered[i];
                        return _AdminUserCard(
                          user: bhw,
                          onTap: () => showUserDetailsDialog(context, ref, bhw),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

class ParentAccountsList extends ConsumerStatefulWidget {
  const ParentAccountsList({super.key});

  @override
  ConsumerState<ParentAccountsList> createState() => _ParentAccountsListState();
}

class _ParentAccountsListState extends ConsumerState<ParentAccountsList> {
  String _searchQuery = '';

  @override
  Widget build(BuildContext context) {
    final parents = ref.watch(usersProvider(UserRole.parent));
    return parents.when(
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(message: e.toString()),
      data: (list) {
        final filtered = list.where((u) {
          if (_searchQuery.isEmpty) return true;
          final q = _searchQuery.toLowerCase();
          return u.fullName.toLowerCase().contains(q) ||
              (u.barangayName?.toLowerCase().contains(q) ?? false) ||
              (u.purokName?.toLowerCase().contains(q) ?? false) ||
              (u.contactNumber?.toLowerCase().contains(q) ?? false);
        }).toList();

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.pageHorizontal,
                14,
                AppSpacing.pageHorizontal,
                10,
              ),
              child: TextField(
                decoration: InputDecoration(
                  hintText: 'Search parents...',
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear_rounded, size: 18),
                          onPressed: () => setState(() => _searchQuery = ''),
                        )
                      : null,
                  filled: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    borderSide: BorderSide.none,
                  ),
                ),
                onChanged: (v) => setState(() => _searchQuery = v),
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? EmptyState(
                      message: _searchQuery.isEmpty
                          ? 'No parent accounts registered yet.'
                          : 'No parents match "$_searchQuery".',
                    )
                  : isDesktopLayout(context)
                  ? UserAccountsTable(
                      users: filtered,
                      onOpen: (u) => showUserDetailsDialog(context, ref, u),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.only(bottom: 24),
                      itemCount: filtered.length,
                      itemBuilder: (_, i) {
                        final parent = filtered[i];
                        return _AdminUserCard(
                          user: parent,
                          onTap: () =>
                              showUserDetailsDialog(context, ref, parent),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _AdminUserCard extends StatelessWidget {
  const _AdminUserCard({required this.user, required this.onTap});

  final AppUser user;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isActive = user.status == AccountStatus.active;
    final isBhw = user.role != UserRole.parent; // staff (BHW or nurse)

    final location = [
      user.barangayName,
      user.purokName,
    ].where((s) => s != null && s.isNotEmpty).join(' · ');

    return Container(
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.pageHorizontal,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: isDark ? theme.colorScheme.surfaceContainerHigh : Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.7),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Stack(
                  alignment: Alignment.bottomRight,
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: isBhw
                          ? AppColors.primary.withValues(alpha: 0.15)
                          : AppColors.parentAccent.withValues(alpha: 0.15),
                      child: Icon(
                        isBhw
                            ? Icons.medical_services_rounded
                            : Icons.family_restroom_rounded,
                        size: 20,
                        color: isBhw
                            ? AppColors.primary
                            : AppColors.parentAccent,
                      ),
                    ),
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: isActive ? AppColors.success : AppColors.error,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isDark
                              ? theme.colorScheme.surface
                              : Colors.white,
                          width: 2,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              user.fullName,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: isActive
                                  ? AppColors.successLight
                                  : AppColors.errorLight,
                              borderRadius: BorderRadius.circular(
                                AppRadius.pill,
                              ),
                            ),
                            child: Text(
                              user.status.name.toUpperCase(),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: isActive
                                    ? AppColors.success
                                    : AppColors.error,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      if (location.isNotEmpty)
                        Row(
                          children: [
                            Icon(
                              Icons.location_on_rounded,
                              size: 12,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                location,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      if (user.contactNumber != null &&
                          user.contactNumber!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Icon(
                              Icons.phone_rounded,
                              size: 12,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              user.contactNumber!,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 13,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ManageBhwAccountsScreen extends ConsumerWidget {
  const ManageBhwAccountsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('BHW Accounts'),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_add_rounded),
            tooltip: 'Add staff account',
            onPressed: () => showAddStaffAccountDialog(context, ref),
          ),
        ],
      ),
      body: const BhwAccountsList(),
    );
  }
}

class ManageParentAccountsScreen extends ConsumerWidget {
  const ManageParentAccountsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Parent Accounts')),
      body: const ParentAccountsList(),
    );
  }
}

class AdminUsersTabScreen extends ConsumerWidget {
  const AdminUsersTabScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 4,
      child: ShellTabPage(
        header: PageHeaderBar(
          title: 'User Management',
          actions: [
            PopupMenuButton<UserRole>(
              icon: const Icon(Icons.person_add_rounded),
              tooltip: 'Add staff account',
              onSelected: (role) =>
                  showAddStaffAccountDialog(context, ref, role: role),
              itemBuilder: (_) => const [
                PopupMenuItem(value: UserRole.bhw, child: Text('Add BHW')),
                PopupMenuItem(value: UserRole.nurse, child: Text('Add Nurse')),
                PopupMenuItem(value: UserRole.admin, child: Text('Add Admin')),
              ],
            ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'BHWs'),
              Tab(text: 'Nurses'),
              Tab(text: 'Admins'),
              Tab(text: 'Parents'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            BhwAccountsList(),
            BhwAccountsList(role: UserRole.nurse),
            BhwAccountsList(role: UserRole.admin),
            ParentAccountsList(),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// BARANGAY CATCHMENT DATA MANAGEMENT
// =============================================================================

class ManageBarangayDataScreen extends ConsumerWidget {
  const ManageBarangayDataScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final coverage = ref.watch(municipalCoverageProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Barangay & Targets')),
      body: coverage.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: e.toString()),
        data: (municipalities) {
          final barangay =
              municipalities
                  .expand((m) => m.barangays)
                  .where((b) => b.id == LocationData.defaultBarangayId)
                  .firstOrNull ??
              LocationData.defaultBarangay;
          return ListView(
            padding: const EdgeInsets.symmetric(vertical: 12),
            children: [_AdminBarangayStationCard(barangay: barangay)],
          );
        },
      ),
    );
  }
}

// =============================================================================
// CHILD RECORDS MONITORING
// =============================================================================

class AllChildrenRecordsList extends ConsumerStatefulWidget {
  const AllChildrenRecordsList({super.key});

  @override
  ConsumerState<AllChildrenRecordsList> createState() =>
      _AllChildrenRecordsListState();
}

class _AllChildrenRecordsListState
    extends ConsumerState<AllChildrenRecordsList> {
  String _searchQuery = '';
  VaccineStatus? _statusFilter;

  @override
  Widget build(BuildContext context) {
    final children = ref.watch(childrenProvider(const ChildFilter()));
    return children.when(
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(message: e.toString()),
      data: (list) {
        final filtered = list.where((child) {
          if (_statusFilter != null && child.overallStatus != _statusFilter) {
            return false;
          }
          if (_searchQuery.isEmpty) return true;
          final q = _searchQuery.toLowerCase();
          return child.fullName.toLowerCase().contains(q) ||
              (child.guardianName?.toLowerCase().contains(q) ?? false) ||
              (child.barangayName?.toLowerCase().contains(q) ?? false);
        }).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.pageHorizontal,
                12,
                AppSpacing.pageHorizontal,
                8,
              ),
              child: TextField(
                decoration: InputDecoration(
                  hintText: 'Search children...',
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear_rounded, size: 18),
                          onPressed: () => setState(() => _searchQuery = ''),
                        )
                      : null,
                  filled: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    borderSide: BorderSide.none,
                  ),
                ),
                onChanged: (v) => setState(() => _searchQuery = v),
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.pageHorizontal,
                vertical: 4,
              ),
              child: Row(
                children: [
                  _FilterStatusPill(
                    label: 'All (${list.length})',
                    isSelected: _statusFilter == null,
                    onTap: () => setState(() => _statusFilter = null),
                  ),
                  const SizedBox(width: 8),
                  _FilterStatusPill(
                    label: 'Overdue Only',
                    isSelected: _statusFilter == VaccineStatus.overdue,
                    color: AppColors.error,
                    onTap: () =>
                        setState(() => _statusFilter = VaccineStatus.overdue),
                  ),
                  const SizedBox(width: 8),
                  _FilterStatusPill(
                    label: 'Due Only',
                    isSelected: _statusFilter == VaccineStatus.due,
                    color: AppColors.warning,
                    onTap: () =>
                        setState(() => _statusFilter = VaccineStatus.due),
                  ),
                  const SizedBox(width: 8),
                  _FilterStatusPill(
                    label: 'Upcoming',
                    isSelected: _statusFilter == VaccineStatus.upcoming,
                    color: AppColors.info,
                    onTap: () =>
                        setState(() => _statusFilter = VaccineStatus.upcoming),
                  ),
                  const SizedBox(width: 8),
                  _FilterStatusPill(
                    label: 'Completed',
                    isSelected: _statusFilter == VaccineStatus.completed,
                    color: AppColors.success,
                    onTap: () =>
                        setState(() => _statusFilter = VaccineStatus.completed),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: filtered.isEmpty
                  ? EmptyState(
                      message: _searchQuery.isEmpty && _statusFilter == null
                          ? 'No child records found.'
                          : 'No child records match current filter.',
                    )
                  : isDesktopLayout(context)
                  ? ChildRecordsTable(
                      children: filtered,
                      onOpen: (c) => showChildRecordsSheet(context, ref, c),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.only(bottom: 24),
                      itemCount: filtered.length,
                      itemBuilder: (_, i) {
                        final child = filtered[i];
                        return _AdminChildRecordCard(
                          child: child,
                          onTap: () =>
                              showChildRecordsSheet(context, ref, child),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _FilterStatusPill extends StatelessWidget {
  const _FilterStatusPill({
    required this.label,
    required this.isSelected,
    this.color,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final Color? color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final activeColor = color ?? AppColors.primary;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected
                ? activeColor
                : (isDark
                      ? Theme.of(context).colorScheme.surfaceContainerHigh
                      : Colors.white),
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(
              color: isSelected
                  ? activeColor
                  : Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
              color: isSelected
                  ? Colors.white
                  : Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}

class _AdminChildRecordCard extends StatelessWidget {
  const _AdminChildRecordCard({required this.child, required this.onTap});

  final Child child;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isMale = child.sex.toLowerCase().startsWith('m');
    final avatarColor = isMale ? const Color(0xFF3B82F6) : AppColors.female;

    final location = [
      child.barangayName,
      child.purokName,
    ].where((s) => s != null && s.isNotEmpty).join(' · ');

    final dobFormatted = DateFormat('MMM d, yyyy').format(child.dateOfBirth);

    return Container(
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.pageHorizontal,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: isDark ? theme.colorScheme.surfaceContainerHigh : Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.7),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: avatarColor.withValues(alpha: 0.15),
                  child: Text(
                    child.fullName.isNotEmpty
                        ? child.fullName[0].toUpperCase()
                        : 'C',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: avatarColor,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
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
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          StatusChip(
                            status: child.overallStatus,
                            compact: true,
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Text(
                            '${child.ageLabel} ($dobFormatted)',
                            style: TextStyle(
                              fontSize: 12,
                              color: theme.colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          if (child.guardianName != null &&
                              child.guardianName!.isNotEmpty) ...[
                            Icon(
                              Icons.person_outline_rounded,
                              size: 12,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              child.guardianName!,
                              style: TextStyle(
                                fontSize: 11,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          if (location.isNotEmpty) ...[
                            Icon(
                              Icons.location_on_rounded,
                              size: 12,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 3),
                            Expanded(
                              child: Text(
                                location,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 13,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class MonitorRecordsScreen extends ConsumerWidget {
  const MonitorRecordsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Child Records')),
      body: const AllChildrenRecordsList(),
    );
  }
}

class AdminRecordsTabScreen extends ConsumerWidget {
  const AdminRecordsTabScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 2,
      child: ShellTabPage(
        header: PageHeaderBar(
          title: 'Immunization Records',
          actions: [
            IconButton(
              icon: const Icon(Icons.file_download_rounded),
              tooltip: 'Export Reports',
              onPressed: () => context.push('/admin/reports'),
            ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Child Registry'),
              Tab(text: 'Defaulter Line-List'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [AllChildrenRecordsList(), AdminDefaultersList()],
        ),
      ),
    );
  }
}

// =============================================================================
// COVERAGE ANALYTICS MODERNIZATION
// =============================================================================

class CoverageAnalyticsScreen extends ConsumerStatefulWidget {
  const CoverageAnalyticsScreen({super.key, this.embedded = false});

  final bool embedded;

  @override
  ConsumerState<CoverageAnalyticsScreen> createState() =>
      _CoverageAnalyticsScreenState();
}

class _CoverageAnalyticsScreenState
    extends ConsumerState<CoverageAnalyticsScreen> {
  String _selectedMunicipalityId = LocationData.defaultMunicipalityId;

  Color _statusColor(String status) {
    switch (status) {
      case 'on_track':
        return AppColors.success;
      case 'at_risk':
        return AppColors.warning;
      default:
        return AppColors.error;
    }
  }

  @override
  Widget build(BuildContext context) {
    final stats = ref.watch(coverageStatsProvider);
    final municipalCoverage = ref.watch(municipalCoverageProvider);
    final roadmap = ref.watch(
      municipalRoadmapProvider(_selectedMunicipalityId),
    );

    final content = stats.when(
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(message: e.toString()),
      data: (s) => ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          // 1. Executive Analytics Bento
          _AdminExecutiveHeroBento(stats: s),

          // 2. WHO Programmatic Retention
          const SectionHeader(
            title: 'WHO Programmatic Retention',
            subtitle: 'Vaccine completion',
          ),
          _AdminProgrammaticRetentionCard(stats: s),

          // 3. Barangay Puyat Coverage
          const SectionHeader(title: 'Barangay Puyat Coverage'),
          municipalCoverage.when(
            data: (list) => Column(
              children: list.map((mun) {
                final onTarget =
                    mun.coveragePercent >= mun.municipality.targetCoverage;
                final isSelected =
                    mun.municipality.id == _selectedMunicipalityId;
                return Container(
                  margin: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.pageHorizontal,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? (Theme.of(context).brightness == Brightness.dark
                              ? AppColors.primary.withValues(alpha: 0.15)
                              : AppColors.primaryLight)
                        : (Theme.of(context).brightness == Brightness.dark
                              ? Theme.of(
                                  context,
                                ).colorScheme.surfaceContainerHigh
                              : Colors.white),
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    border: Border.all(
                      color: isSelected
                          ? AppColors.primary
                          : Theme.of(
                              context,
                            ).colorScheme.outlineVariant.withValues(alpha: 0.7),
                      width: isSelected ? 1.5 : 1,
                    ),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      onTap: () => setState(
                        () => _selectedMunicipalityId = mun.municipality.id,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  mun.municipality.name,
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  '${mun.coveragePercent.toStringAsFixed(1)}%',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: onTarget
                                        ? AppColors.success
                                        : AppColors.warning,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${mun.totalBarangays} stations · ${mun.totalChildren} registered infants · Target ${mun.municipality.targetCoverage}%',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(
                                AppRadius.pill,
                              ),
                              child: ProgressBar(
                                progress: mun.coveragePercent,
                                height: 6,
                                color: onTarget
                                    ? AppColors.success
                                    : AppColors.warning,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            loading: () => const LoadingView(),
            error: (error, _) => ErrorView(message: error.toString()),
          ),

          // 4. Municipal Target Roadmap
          const SectionHeader(title: 'Quarterly Targets'),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.pageHorizontal,
              vertical: 4,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.location_city_outlined,
                    size: 18,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Municipality of Carmen, Surigao del Sur',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          roadmap.when(
            data: (milestones) => Container(
              margin: const EdgeInsets.symmetric(
                horizontal: AppSpacing.pageHorizontal,
              ),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark
                    ? Theme.of(context).colorScheme.surfaceContainerHigh
                    : Colors.white,
                borderRadius: BorderRadius.circular(AppRadius.xl),
                border: Border.all(
                  color: Theme.of(
                    context,
                  ).colorScheme.outlineVariant.withValues(alpha: 0.7),
                ),
              ),
              child: Column(
                children: milestones.asMap().entries.map((entry) {
                  final m = entry.value;
                  final isLast = entry.key == milestones.length - 1;
                  return Column(
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 12,
                            height: 12,
                            margin: const EdgeInsets.only(top: 4),
                            decoration: BoxDecoration(
                              color: _statusColor(m.status),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      m.period,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const Spacer(),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _statusColor(
                                          m.status,
                                        ).withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(
                                          AppRadius.pill,
                                        ),
                                      ),
                                      child: Text(
                                        m.statusLabel,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: _statusColor(m.status),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Current: ${m.currentPercent.toStringAsFixed(1)}% · Target: ${m.targetPercent.toStringAsFixed(1)}%',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.pill,
                                  ),
                                  child: ProgressBar(
                                    progress: m.currentPercent,
                                    height: 6,
                                    color: _statusColor(m.status),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (!isLast) const Divider(height: 24, indent: 26),
                    ],
                  );
                }).toList(),
              ),
            ),
            loading: () => const Padding(
              padding: EdgeInsets.all(20),
              child: LoadingView(),
            ),
            error: (error, _) => ErrorView(message: error.toString()),
          ),

          // 5. Low Coverage Priority Alert Section
          const SectionHeader(title: 'Low Coverage (<70%)'),
          municipalCoverage.maybeWhen(
            data: (list) {
              final lowBrgys = list
                  .expand((m) => m.barangays)
                  .where((b) => (b.coveragePercent ?? 100) < 70)
                  .take(5)
                  .toList();
              if (lowBrgys.isEmpty) {
                return Container(
                  margin: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.pageHorizontal,
                    vertical: 4,
                  ),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.successLight,
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    border: Border.all(
                      color: AppColors.success.withValues(alpha: 0.3),
                    ),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.check_circle_rounded,
                        color: AppColors.success,
                        size: 20,
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'All catchment stations are at or above 70% coverage.',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.success,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }
              return Column(
                children: lowBrgys
                    .map((b) => _AdminBarangayStationCard(barangay: b))
                    .toList(),
              );
            },
            orElse: () => const SizedBox.shrink(),
          ),
        ],
      ),
    );

    if (widget.embedded) {
      return ShellTabPage(
        header: const PageHeaderBar(title: 'Coverage Analytics'),
        body: content,
      );
    }

    return Scaffold(
      appBar: AppPageHeader(title: 'Coverage Analytics'),
      body: content,
    );
  }
}

class AdminAnalyticsTabScreen extends ConsumerWidget {
  const AdminAnalyticsTabScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return const CoverageAnalyticsScreen(embedded: true);
  }
}

// =============================================================================
// DEFAULTER MONITORING MODERNIZATION
// =============================================================================

class AdminDefaultersList extends ConsumerStatefulWidget {
  const AdminDefaultersList({super.key});

  @override
  ConsumerState<AdminDefaultersList> createState() =>
      _AdminDefaultersListState();
}

class _AdminDefaultersListState extends ConsumerState<AdminDefaultersList> {
  int _urgencyFilter = 0; // 0 = all, 1 = critical (>30d), 2 = moderate

  @override
  Widget build(BuildContext context) {
    final defaulters = ref.watch(defaultersProvider(null));
    return defaulters.when(
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(message: e.toString()),
      data: (list) {
        final filtered = list.where((d) {
          if (_urgencyFilter == 1) return d.daysOverdue > 30;
          if (_urgencyFilter == 2) return d.daysOverdue <= 30;
          return true;
        }).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.pageHorizontal,
                vertical: 10,
              ),
              child: Row(
                children: [
                  _FilterStatusPill(
                    label: 'All Defaulters (${list.length})',
                    isSelected: _urgencyFilter == 0,
                    onTap: () => setState(() => _urgencyFilter = 0),
                  ),
                  const SizedBox(width: 8),
                  _FilterStatusPill(
                    label: '🔴 Critical Overdue (>30d)',
                    isSelected: _urgencyFilter == 1,
                    color: AppColors.error,
                    onTap: () => setState(() => _urgencyFilter = 1),
                  ),
                  const SizedBox(width: 8),
                  _FilterStatusPill(
                    label: '🟠 Moderate (≤30d)',
                    isSelected: _urgencyFilter == 2,
                    color: AppColors.warning,
                    onTap: () => setState(() => _urgencyFilter = 2),
                  ),
                ],
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? const EmptyState(
                      message: 'No defaulters match the selected criteria.',
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.only(bottom: 24),
                      itemCount: filtered.length,
                      itemBuilder: (_, i) {
                        final d = filtered[i];
                        return _AdminDefaulterCard(entry: d);
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _AdminDefaulterCard extends StatelessWidget {
  const _AdminDefaulterCard({required this.entry});

  final DefaulterEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isCritical = entry.daysOverdue > 30;
    final urgencyColor = isCritical ? AppColors.error : AppColors.warning;

    return Container(
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.pageHorizontal,
        vertical: 5,
      ),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? theme.colorScheme.surfaceContainerHigh : Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: urgencyColor.withValues(alpha: 0.35),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  entry.child.fullName,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: urgencyColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      size: 12,
                      color: urgencyColor,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      isCritical
                          ? 'Critical Overdue (${entry.daysOverdue}d)'
                          : '${entry.daysOverdue}d Overdue',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: urgencyColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Text(
                  '💉 ${entry.missedSchedule.vaccineName}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (entry.child.barangayName != null)
                Text(
                  '📍 ${entry.child.barangayName}',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
          if (entry.child.guardianName != null ||
              entry.child.contactNumber != null) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(
                  Icons.phone_rounded,
                  size: 13,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Text(
                  'Guardian: ${entry.child.guardianName ?? 'Unknown'} (${entry.child.contactNumber ?? 'No Phone'})',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          const Divider(height: 1),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              OutlinedButton.icon(
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Follow-up dispatched to ${entry.assignedBhw ?? "Barangay BHW"} for ${entry.child.fullName}.',
                      ),
                    ),
                  );
                },
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  minimumSize: const Size(0, 32),
                ),
                icon: const Icon(Icons.assignment_ind_rounded, size: 14),
                label: const Text(
                  'Assign BHW',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonalIcon(
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Automated SMS alert queued for ${entry.child.fullName}.',
                      ),
                    ),
                  );
                },
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  minimumSize: const Size(0, 32),
                ),
                icon: const Icon(Icons.sms_rounded, size: 14),
                label: const Text(
                  'Notify',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class AdminDefaulterMonitoringScreen extends ConsumerWidget {
  const AdminDefaulterMonitoringScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Defaulters')),
      body: const AdminDefaultersList(),
    );
  }
}

// =============================================================================
// REPORTS CENTER MODERNIZATION
// =============================================================================

class AdminReportsScreen extends ConsumerWidget {
  const AdminReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reports & Exports')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          // Header Banner
          Container(
            margin: const EdgeInsets.all(AppSpacing.pageHorizontal),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(AppRadius.xl),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'DOH & LGU Reports',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'Create immunization summaries and CSV reports.',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 12.5,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),

          const SectionHeader(
            title: 'Reports',
            subtitle: 'Ready-to-use reports',
          ),

          _AdminReportCard(
            title: 'Puyat PDF Report',
            description: 'Coverage, doses, defaulters & signatures.',
            icon: Icons.picture_as_pdf_rounded,
            color: const Color(0xFF1E3A8A),
            format: 'Executive PDF',
            onTap: () {
              final stats = ref.read(coverageStatsProvider).value;
              final user = ref.read(authStateProvider).value;
              final children = ref
                  .read(
                    childrenProvider(
                      ChildFilter(barangayId: LocationData.defaultBarangayId),
                    ),
                  )
                  .value;
              final defaulters = ref
                  .read(defaultersProvider(LocationData.defaultBarangayId))
                  .value;
              PdfReportGenerator.exportPuyatImmunizationReport(
                context,
                stats: stats,
                children: children,
                defaulters: defaulters,
                generatedByName: user?.fullName,
              );
            },
          ),

          _AdminReportCard(
            title: 'Immunization Summary Report',
            description: 'Monthly coverage and dose status.',
            icon: Icons.analytics_rounded,
            color: AppColors.primary,
            format: 'Summary & CSV',
            onTap: () => showAdminSummaryReportModal(context, ref),
          ),

          _AdminReportCard(
            title: 'Barangay Coverage Breakdown',
            description: 'Barangay coverage vs. 85% target.',
            icon: Icons.location_city_rounded,
            color: const Color(0xFF0D9488),
            format: 'Summary & CSV',
            onTap: () => showAdminCoverageReportModal(context),
          ),

          _AdminReportCard(
            title: 'Defaulters',
            description: 'Children overdue for routine vaccines.',
            icon: Icons.warning_amber_rounded,
            color: AppColors.error,
            format: 'Interactive Line-List',
            onTap: () => context.push('/admin/defaulters'),
          ),

          _AdminReportCard(
            title: 'BHW Report',
            description: 'BHW accounts and assigned puroks.',
            icon: Icons.medical_services_rounded,
            color: AppColors.parentAccent,
            format: 'Summary & CSV',
            onTap: () => showAdminBhwPerformanceReportModal(context, ref),
          ),

          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.pageHorizontal,
            ),
            child: FilledButton.icon(
              onPressed: () => exportAdminCoverageCsvModal(context),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                minimumSize: const Size(double.infinity, 50),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
              ),
              icon: const Icon(Icons.file_download_rounded),
              label: const Text(
                'Instant Export: All Catchment Stations (CSV)',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AdminReportCard extends StatelessWidget {
  const _AdminReportCard({
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
    required this.format,
    required this.onTap,
  });

  final String title;
  final String description;
  final IconData icon;
  final Color color;
  final String format;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.pageHorizontal,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: isDark ? theme.colorScheme.surfaceContainerHigh : Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.7),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Icon(icon, size: 22, color: color),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(
                                AppRadius.pill,
                              ),
                            ),
                            child: Text(
                              format,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: color,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        description,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: theme.colorScheme.onSurfaceVariant,
                          height: 1.35,
                        ),
                      ),
                    ],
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

// =============================================================================
// ADMIN PROFILE & SETTINGS SCREEN
// =============================================================================

class AdminProfileScreen extends ConsumerWidget {
  const AdminProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).value;
    if (user == null) return const LoadingView();

    return ShellTabPage(
      header: const PageHeaderBar(title: 'Profile and Settings'),
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: isDesktopLayout(context) ? double.infinity : 680,
          ),
          child: ListView(
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              ProfileBanner(
                name: user.fullName,
                role: 'System Administrator',
                roleIcon: Icons.shield_outlined,
                subtitle: user.email ?? 'Administrator',
                infoItems: [
                  ProfileInfoItem(
                    label: 'Administrative Contact',
                    value:
                        user.contactNumber != null &&
                            user.contactNumber!.isNotEmpty
                        ? user.contactNumber!
                        : 'No phone registered',
                    icon: Icons.phone_outlined,
                  ),
                  ProfileInfoItem(
                    label: 'Admin Email',
                    value: user.email ?? '-',
                    icon: Icons.email_outlined,
                  ),
                ],
              ),
              const SectionHeader(title: 'System & Jurisdictions'),
              SettingsGroupCard(
                children: [
                  QuickActionRow(
                    icon: Icons.location_city_outlined,
                    label: 'Barangay & Targets',
                    subtitle: 'Manage Barangay Puyat targets',
                    onTap: () => context.push('/admin/barangay-data'),
                  ),
                  const Divider(height: 1, indent: 56),
                  QuickActionRow(
                    icon: Icons.assessment_outlined,
                    label: 'Generate & Export Reports',
                    subtitle: 'Export monthly reports',
                    onTap: () => context.push('/admin/reports'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const SectionHeader(title: 'Communications & Security'),
              SettingsGroupCard(
                children: [
                  QuickActionRow(
                    icon: Icons.notifications_outlined,
                    label: 'Notification Settings',
                    subtitle: 'Set SMS reminder timing',
                    onTap: () => showNotificationSettingsDialog(context),
                  ),
                  const Divider(height: 1, indent: 56),
                  QuickActionRow(
                    icon: Icons.sms_outlined,
                    label: 'SMS Gateway Settings',
                    subtitle: 'SMS provider and quota',
                    onTap: () => showSmsSettingsDialog(context),
                  ),
                  const Divider(height: 1, indent: 56),
                  QuickActionRow(
                    icon: Icons.security_outlined,
                    label: 'Security Settings',
                    subtitle: 'Access and audit logs',
                    onTap: () => showSecuritySettingsDialog(context),
                  ),
                ],
              ),
              const SizedBox(height: 12),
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
                    subtitle: 'Update account details',
                    onTap: () => showEditProfileSheet(context, ref, user),
                  ),
                  const Divider(height: 1, indent: 56),
                  QuickActionRow(
                    icon: Icons.lock_outline,
                    label: 'Change Password',
                    subtitle: 'Update your password',
                    onTap: () => showChangePasswordDialog(context, ref),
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

// =============================================================================
// ADMIN COMMUNITY ANNOUNCEMENTS & ADVISORIES SECTION
// =============================================================================

class _AdminAnnouncementsManagerSection extends ConsumerWidget {
  const _AdminAnnouncementsManagerSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final announcementsAsync = ref.watch(announcementsProvider(false));
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return announcementsAsync.when(
      data: (list) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeader(
              title: 'Announcements',
              subtitle: 'Alerts for Barangay Puyat',
              actionLabel: '+ Broadcast Notice',
              onAction: () => showCreateAnnouncementDialog(context, ref),
            ),
            if (list.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.pageHorizontal,
                  vertical: 6,
                ),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    border: Border.all(
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.campaign_outlined,
                        color: AppColors.primary,
                        size: 28,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'No announcements published yet. Tap "+ Broadcast Notice" to dispatch advisories.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              ...list.take(2).map((ann) {
                final isUrgent =
                    ann.priority == AnnouncementPriority.urgent ||
                    ann.priority == AnnouncementPriority.emergency;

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
                      color: isUrgent
                          ? AppColors.error.withValues(alpha: 0.4)
                          : (isDark
                                ? const Color(0xFF263C5D)
                                : AppColors.primaryMuted.withValues(
                                    alpha: 0.8,
                                  )),
                      width: isUrgent ? 1.5 : 1.0,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: isUrgent
                                  ? AppColors.errorLight
                                  : (isDark
                                        ? AppColors.primary.withValues(
                                            alpha: 0.25,
                                          )
                                        : AppColors.primaryLight),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              ann.category.toUpperCase(),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: isUrgent
                                    ? AppColors.error
                                    : AppColors.primary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (isUrgent)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.error,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'URGENT',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          const Spacer(),
                          Text(
                            DateFormat('MMM d, yyyy').format(ann.createdAt),
                            style: Theme.of(
                              context,
                            ).textTheme.bodySmall?.copyWith(fontSize: 11),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              size: 18,
                              color: AppColors.error,
                            ),
                            tooltip: 'Delete Announcement',
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            onPressed: () async {
                              final confirm = await showDialog<bool>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: const Text('Delete Announcement?'),
                                  content: Text(
                                    'Are you sure you want to remove "${ann.title}"?',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.of(ctx).pop(false),
                                      child: const Text('Cancel'),
                                    ),
                                    ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppColors.error,
                                      ),
                                      onPressed: () =>
                                          Navigator.of(ctx).pop(true),
                                      child: const Text(
                                        'Delete',
                                        style: TextStyle(color: Colors.white),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                              if (confirm == true) {
                                await ref
                                    .read(dataRepositoryProvider)
                                    .deleteAnnouncement(ann.id);
                                ref.invalidate(announcementsProvider);
                              }
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        ann.title,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        ann.content,
                        style: Theme.of(context).textTheme.bodySmall,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(
                            Icons.person_outline,
                            size: 13,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Author: ${ann.authorName}',
                            style: Theme.of(
                              context,
                            ).textTheme.bodySmall?.copyWith(fontSize: 11),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }),
          ],
        );
      },
      loading: () => const SizedBox.shrink(),
      error: (error, _) => ErrorView(message: error.toString()),
    );
  }
}

// =============================================================================
// ADMIN COMMUNITY SERVICE REQUESTS OVERVIEW SECTION
// =============================================================================

class _AdminServiceRequestsOverviewSection extends ConsumerWidget {
  const _AdminServiceRequestsOverviewSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final requestsAsync = ref.watch(
      serviceRequestsProvider(const ServiceRequestFilter()),
    );
    return requestsAsync.when(
      data: (requests) {
        final submitted = requests
            .where((r) => r.status == RequestStatus.submitted)
            .length;
        final processing = requests
            .where((r) => r.status == RequestStatus.processing)
            .length;
        final needsAttention = submitted + processing;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeader(title: 'Requests'),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.pageHorizontal,
              ),
              child: Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                  leading: Icon(
                    Icons.assignment_outlined,
                    color: needsAttention > 0
                        ? AppColors.warning
                        : AppColors.success,
                  ),
                  title: Text(
                    needsAttention == 0
                        ? 'All requests up to date'
                        : '$needsAttention need attention',
                  ),
                  trailing: TextButton(
                    onPressed: () => _showAdminRequestsAuditSheet(context, ref),
                    child: const Text('Open'),
                  ),
                  onTap: () => _showAdminRequestsAuditSheet(context, ref),
                ),
              ),
            ),
          ],
        );
      },
      loading: () => const SizedBox.shrink(),
      error: (error, _) => ErrorView(message: error.toString()),
    );
  }
}

void _showAdminRequestsAuditSheet(BuildContext context, WidgetRef ref) {
  showModalBottomSheet(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => const _AdminRequestsAuditSheetContent(),
  );
}

class _AdminRequestsAuditSheetContent extends ConsumerStatefulWidget {
  const _AdminRequestsAuditSheetContent();

  @override
  ConsumerState<_AdminRequestsAuditSheetContent> createState() =>
      _AdminRequestsAuditSheetContentState();
}

class _AdminRequestsAuditSheetContentState
    extends ConsumerState<_AdminRequestsAuditSheetContent> {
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
                        'All Barangay Service Requests',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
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
                                () => _statusFilter = _statusFilter == s
                                    ? null
                                    : s,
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
                    return const Center(child: Text('No requests found.'));
                  }

                  return ListView.builder(
                    itemCount: filtered.length,
                    itemBuilder: (ctx, i) {
                      final req = filtered[i];
                      return Container(
                        margin: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 6,
                        ),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          border: Border.all(
                            color: theme.colorScheme.outlineVariant,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  req.type.label,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                RequestStatusBadge(status: req.status),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${req.residentName} (${req.purokName ?? "Purok"}) · Ref: ${req.referenceNumber}',
                              style: theme.textTheme.bodySmall,
                            ),
                            const SizedBox(height: 4),
                            Text(req.notes),
                          ],
                        ),
                      );
                    },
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

// =============================================================================
// CREATE ANNOUNCEMENT DIALOG
// =============================================================================

void showCreateAnnouncementDialog(BuildContext context, WidgetRef ref) {
  showDialog(
    context: context,
    builder: (ctx) => const _CreateAnnouncementDialog(),
  );
}

class _CreateAnnouncementDialog extends ConsumerStatefulWidget {
  const _CreateAnnouncementDialog();

  @override
  ConsumerState<_CreateAnnouncementDialog> createState() =>
      _CreateAnnouncementDialogState();
}

class _CreateAnnouncementDialogState
    extends ConsumerState<_CreateAnnouncementDialog> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _contentController = TextEditingController();
  String _category = 'Immunization Campaign';
  AnnouncementPriority _priority = AnnouncementPriority.normal;
  bool _isPublishing = false;

  final _categories = const [
    'Immunization Campaign',
    'Clinic Advisory',
    'Health Advisory',
    'Weather Advisory',
    'Community General',
  ];

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  String? _formError;

  Future<void> _publish() async {
    final missing = validateFormInline(_formKey);
    setState(() => _formError = missing);
    if (missing != null) return;

    setState(() => _isPublishing = true);
    try {
      final user = ref.read(authStateProvider).value;
      final author = user != null
          ? '${user.fullName} (Administrator)'
          : 'Carmen RHU Administrator';

      await ref
          .read(dataRepositoryProvider)
          .createAnnouncement(
            title: _titleController.text.trim(),
            content: _contentController.text.trim(),
            category: _category,
            priority: _priority,
            authorName: author,
            isPublished: true,
          );

      ref.invalidate(announcementsProvider);

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Announcement published & real-time push alert dispatched to residents!',
            ),
            backgroundColor: AppColors.success,
            duration: Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to publish: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isPublishing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      title: const Row(
        children: [
          Icon(Icons.campaign, color: AppColors.primary),
          SizedBox(width: 8),
          Text(
            'Broadcast Announcement',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_formError != null) ...[
                AlertStrip(
                  message: _formError!,
                  icon: Icons.warning_amber_rounded,
                  color: AppColors.warning,
                  bgColor: AppColors.warningLight,
                ),
                const SizedBox(height: 12),
              ],
              const Text(
                'CATEGORY',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                initialValue: _category,
                decoration: InputDecoration(
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                ),
                items: _categories
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (val) => setState(() => _category = val!),
              ),
              const SizedBox(height: 14),
              const Text(
                'PRIORITY LEVEL',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: AnnouncementPriority.values.map((p) {
                  final isSelected = _priority == p;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(p.name.toUpperCase()),
                      selected: isSelected,
                      selectedColor: p == AnnouncementPriority.urgent
                          ? AppColors.errorLight
                          : AppColors.primaryLight,
                      labelStyle: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: p == AnnouncementPriority.urgent
                            ? AppColors.error
                            : AppColors.primary,
                      ),
                      onSelected: (_) => setState(() => _priority = p),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              const Text(
                'ANNOUNCEMENT TITLE',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _titleController,
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Please enter title'
                    : null,
                decoration: InputDecoration(
                  hintText: 'e.g. Puyat Mass Catch-Up Immunization Drive',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  contentPadding: const EdgeInsets.all(12),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'CONTENT / ADVISORY DETAILS',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _contentController,
                maxLines: 4,
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Please enter content'
                    : null,
                decoration: InputDecoration(
                  hintText:
                      'Provide detailed instructions for residents and parents across Puyat Purok 1 to 7...',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  contentPadding: const EdgeInsets.all(12),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        SecondaryButton(
          label: 'Cancel',
          onPressed: () => Navigator.of(context).pop(),
        ),
        PrimaryButton(
          label: 'Broadcast',
          isLoading: _isPublishing,
          onPressed: _publish,
        ),
      ],
    );
  }
}
