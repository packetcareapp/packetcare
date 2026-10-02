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
import '../../widgets/layout_widgets.dart';
import '../../widgets/profile_dialogs.dart';

// =============================================================================
// REPORT HELPER FUNCTIONS
// =============================================================================

void showAdminSummaryReportModal(BuildContext context, WidgetRef ref) {
  final stats = ref.read(coverageStatsProvider).value;
  final text = '''
PAKET CARE - IMMUNIZATION SUMMARY REPORT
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
  final text = '''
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
        hero: ScreenHero(
          title: 'Carmen RHU',
          subtitle: 'Barangay Puyat Catchment & EPI Surveillance',
          badge: 'HEALTHCARE ADMINISTRATOR',
          bottom: StatsBand(
            items: [
              StatItem(
                value: '${s.totalChildren}',
                label: 'Registered',
                icon: Icons.child_care_rounded,
              ),
              StatItem(
                value: '${s.due}',
                label: 'Due Now',
                color: AppColors.warning,
                icon: Icons.schedule_rounded,
              ),
              StatItem(
                value: '${s.overdue}',
                label: 'Overdue',
                color: AppColors.error,
                icon: Icons.warning_amber_rounded,
              ),
            ],
          ),
        ),
        children: [
          // 1. Executive Bento Coverage Hero
          _AdminExecutiveHeroBento(stats: s),

          // 2. Urgent Defaulter Alert Bar
          defaulters.when(
            data: (list) => list.isNotEmpty
                ? _AdminUrgentDefaulterBanner(
                    defaultersCount: list.length,
                    onTap: () => context.push('/admin/defaulters'),
                  )
                : const SizedBox.shrink(),
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
          ),

          // 3. Quick Actions Ribbon
          const SectionHeader(
            title: 'Administrative Actions',
            subtitle: 'Immediate staff operations & clinical reporting',
          ),
          _AdminQuickActionsBar(ref: ref),

          // 4. Workforce & Caregiver Bento Cards
          const SectionHeader(
            title: 'Catchment Workforce & Registry',
            subtitle: 'Active community deployment',
          ),
          _AdminWorkforceBento(
            bhwsCount: bhws.value?.length ?? 0,
            parentsCount: parents.value?.length ?? 0,
          ),

          // 5. WHO Retention & Dropout Monitor Card
          const SectionHeader(
            title: 'EPI Performance Benchmark',
            subtitle: 'WHO Programmatic Retention & Completion Standards',
          ),
          _AdminProgrammaticRetentionCard(stats: s),

          // 6. Priority Barangay Surveillance Preview
          const SectionHeader(
            title: 'Catchment Station Surveillance',
            subtitle: 'Barangay health station performance monitoring',
          ),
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
        color: isDark
            ? theme.colorScheme.surfaceContainerHigh
            : Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.7),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.04),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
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
                            fontWeight: FontWeight.w800,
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
                        fontSize: 10.5,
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
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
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
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                    color: AppColors.error,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Infants missed critical routine doses exceeding safe interval.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 11.5,
                    color: isDark ? AppColors.darkTextSecondary : const Color(0xFF7F1D1D),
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
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.pageHorizontal,
        vertical: 4,
      ),
      child: Row(
        children: [
          _AdminQuickActionChip(
            icon: Icons.person_add_rounded,
            label: 'Add BHW',
            color: AppColors.primary,
            onTap: () => showAddBhwDialog(context, ref),
          ),
          const SizedBox(width: 10),
          _AdminQuickActionChip(
            icon: Icons.file_download_rounded,
            label: 'Export CSV',
            color: AppColors.success,
            onTap: () => exportAdminCoverageCsvModal(context),
          ),
          const SizedBox(width: 10),
          _AdminQuickActionChip(
            icon: Icons.analytics_rounded,
            label: 'Deep Analytics',
            color: const Color(0xFF8B5CF6),
            onTap: () => context.go('/admin/analytics'),
          ),
          const SizedBox(width: 10),
          _AdminQuickActionChip(
            icon: Icons.warning_rounded,
            label: 'Defaulters',
            color: AppColors.error,
            onTap: () => context.push('/admin/defaulters'),
          ),
          const SizedBox(width: 10),
          _AdminQuickActionChip(
            icon: Icons.map_rounded,
            label: 'Catchment',
            color: const Color(0xFF0D9488),
            onTap: () => context.push('/admin/barangay-data'),
          ),
          const SizedBox(width: 10),
          _AdminQuickActionChip(
            icon: Icons.assessment_rounded,
            label: 'Reports',
            color: AppColors.warning,
            onTap: () => context.push('/admin/reports'),
          ),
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
            boxShadow: [
              if (!isDark)
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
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
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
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
              color: const Color(0xFF8B5CF6),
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
              color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.7),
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
                  fontWeight: FontWeight.w800,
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
                  fontSize: 10.5,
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
        ? ((stats.completed / (stats.totalChildren * 10)) * 100).clamp(70.0, 96.5)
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
        color: isDark
            ? theme.colorScheme.surfaceContainerHigh
            : Colors.white,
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
                        fontWeight: FontWeight.w800,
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
                  color: isOptimal ? AppColors.successLight : AppColors.warningLight,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  isOptimal ? 'Optimal (<10%)' : 'Watch Status',
                  style: TextStyle(
                    fontSize: 10.5,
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
                        fontWeight: FontWeight.w800,
                        color: isOptimal ? AppColors.success : AppColors.warning,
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
                        fontWeight: FontWeight.w800,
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
            padding: EdgeInsets.symmetric(horizontal: AppSpacing.pageHorizontal),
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
      error: (_, _) => const SizedBox.shrink(),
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
        color: isDark
            ? theme.colorScheme.surfaceContainerHigh
            : Colors.white,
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
                        fontWeight: FontWeight.w800,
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
                          fontWeight: FontWeight.w800,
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
  const BhwAccountsList({super.key});

  @override
  ConsumerState<BhwAccountsList> createState() => _BhwAccountsListState();
}

class _BhwAccountsListState extends ConsumerState<BhwAccountsList> {
  String _searchQuery = '';

  @override
  Widget build(BuildContext context) {
    final bhws = ref.watch(usersProvider(UserRole.bhw));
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
                  hintText: 'Search BHW by name, barangay, or phone...',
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
                          ? 'No BHW accounts registered yet.'
                          : 'No BHWs match "$_searchQuery".',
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
                  hintText: 'Search parent by name, barangay, or phone...',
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
    final isBhw = user.role == UserRole.bhw;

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
                          : const Color(0xFF8B5CF6).withValues(alpha: 0.15),
                      child: Icon(
                        isBhw
                            ? Icons.medical_services_rounded
                            : Icons.family_restroom_rounded,
                        size: 20,
                        color: isBhw ? AppColors.primary : const Color(0xFF8B5CF6),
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
                              borderRadius: BorderRadius.circular(AppRadius.pill),
                            ),
                            child: Text(
                              isActive ? 'ACTIVE' : 'DISABLED',
                              style: TextStyle(
                                fontSize: 10,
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
            tooltip: 'Add BHW Account',
            onPressed: () => showAddBhwDialog(context, ref),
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
      length: 2,
      child: ShellTabPage(
        header: PageHeaderBar(
          title: 'User Management',
          actions: [
            IconButton(
              icon: const Icon(Icons.person_add_rounded),
              tooltip: 'Add BHW Account',
              onPressed: () => showAddBhwDialog(context, ref),
            ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'BHW Accounts'),
              Tab(text: 'Parent Accounts'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [BhwAccountsList(), ParentAccountsList()],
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
      appBar: AppBar(
        title: const Text('Barangay Catchment Stations'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_rounded),
            tooltip: 'Add Barangay',
            onPressed: () => showAddBarangayDialog(context, ref),
          ),
        ],
      ),
      body: coverage.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: e.toString()),
        data: (municipalities) => ListView(
          padding: const EdgeInsets.symmetric(vertical: 12),
          children: [
            for (final mun in municipalities) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                child: Row(
                  children: [
                    Text(
                      mun.municipality.name,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Text(
                        '${mun.totalBarangays} Stations',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              ...mun.barangays.map(
                (b) => _AdminBarangayStationCard(barangay: b),
              ),
              const SizedBox(height: 8),
            ],
          ],
        ),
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
                  hintText: 'Search child name, guardian, or barangay...',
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
                    onTap: () => setState(
                      () => _statusFilter = VaccineStatus.overdue,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _FilterStatusPill(
                    label: 'Due Only',
                    isSelected: _statusFilter == VaccineStatus.due,
                    color: AppColors.warning,
                    onTap: () => setState(() => _statusFilter = VaccineStatus.due),
                  ),
                  const SizedBox(width: 8),
                  _FilterStatusPill(
                    label: 'Upcoming',
                    isSelected: _statusFilter == VaccineStatus.upcoming,
                    color: AppColors.info,
                    onTap: () => setState(
                      () => _statusFilter = VaccineStatus.upcoming,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _FilterStatusPill(
                    label: 'Completed',
                    isSelected: _statusFilter == VaccineStatus.completed,
                    color: AppColors.success,
                    onTap: () => setState(
                      () => _statusFilter = VaccineStatus.completed,
                    ),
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
    final avatarColor = isMale ? const Color(0xFF3B82F6) : const Color(0xFFEC4899);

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
                      fontWeight: FontWeight.w800,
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
                                fontWeight: FontWeight.w800,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          StatusChip(status: child.overallStatus, compact: true),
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
      appBar: AppBar(title: const Text('Monitor Child Records')),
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
            subtitle: 'Routine immunization completion standards',
          ),
          _AdminProgrammaticRetentionCard(stats: s),

          // 3. Municipal Coverage Comparison
          const SectionHeader(
            title: 'Municipal Catchment Coverage',
            subtitle: 'Municipality of Carmen and regional health offices',
          ),
          municipalCoverage.when(
            data: (list) => Column(
              children: list.map((mun) {
                final onTarget =
                    mun.coveragePercent >= mun.municipality.targetCoverage;
                final isSelected = mun.municipality.id == _selectedMunicipalityId;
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
                            ? Theme.of(context).colorScheme.surfaceContainerHigh
                            : Colors.white),
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    border: Border.all(
                      color: isSelected
                          ? AppColors.primary
                          : Theme.of(context)
                              .colorScheme
                              .outlineVariant
                              .withValues(alpha: 0.7),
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
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  '${mun.coveragePercent.toStringAsFixed(1)}%',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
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
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius:
                                  BorderRadius.circular(AppRadius.pill),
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
            error: (_, _) => const SizedBox.shrink(),
          ),

          // 4. Municipal Target Roadmap
          const SectionHeader(
            title: 'LGU Quarterly Target Roadmap',
            subtitle: 'Milestone tracking toward Universal Health Coverage',
          ),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.pageHorizontal,
              vertical: 4,
            ),
            child: DropdownButtonFormField<String>(
              decoration: InputDecoration(
                labelText: 'Select Municipality',
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
              ),
              initialValue: _selectedMunicipalityId,
              items: municipalCoverage.maybeWhen(
                data: (list) => list
                    .map(
                      (m) => DropdownMenuItem(
                        value: m.municipality.id,
                        child: Text(m.municipality.name),
                      ),
                    )
                    .toList(),
                orElse: () => [],
              ),
              onChanged: (v) {
                if (v != null) setState(() => _selectedMunicipalityId = v);
              },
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
                  color: Theme.of(context)
                      .colorScheme
                      .outlineVariant
                      .withValues(alpha: 0.7),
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
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const Spacer(),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _statusColor(m.status)
                                            .withValues(alpha: 0.15),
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
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                ClipRRect(
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.pill),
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
            error: (_, _) => const SizedBox.shrink(),
          ),

          // 5. Low Coverage Priority Alert Section
          const SectionHeader(
            title: 'Catch-Up Campaign Stations (<70%)',
            subtitle: 'Immediate mobile outreach required',
          ),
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
  ConsumerState<AdminDefaultersList> createState() => _AdminDefaultersListState();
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
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3,
                ),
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
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 2,
                ),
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
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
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
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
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
      appBar: AppBar(title: const Text('Defaulter Surveillance')),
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
              gradient: AppColors.heroGradient,
              borderRadius: BorderRadius.circular(AppRadius.xl),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'DOH FHSIS & LGU Reporting',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'Generate verified routine immunization summaries, defaulter line-lists, and standard RFC 4180 CSV exports for regional health offices.',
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
            title: 'Standard Clinical Reports',
            subtitle: 'Pre-formatted regulatory reports',
          ),

          _AdminReportCard(
            title: 'Barangay Puyat Official PDF Report',
            description:
                'Executive modern A4 layout with 7-Purok breakdown, surveillance line-list, and official RHU signatures.',
            icon: Icons.picture_as_pdf_rounded,
            color: const Color(0xFF1E3A8A),
            format: 'Executive PDF',
            onTap: () {
              final stats = ref.read(coverageStatsProvider).value;
              final user = ref.read(authStateProvider).value;
              final children = ref.read(
                childrenProvider(
                  ChildFilter(barangayId: LocationData.defaultBarangayId),
                ),
              ).value;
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
            description:
                'Official monthly FIC progress, completed doses, due, and overdue breakdown.',
            icon: Icons.analytics_rounded,
            color: AppColors.primary,
            format: 'Summary & CSV',
            onTap: () => showAdminSummaryReportModal(context, ref),
          ),

          _AdminReportCard(
            title: 'Barangay Coverage Breakdown',
            description:
                'Station-level performance audit comparing current FIC coverage to 85% target.',
            icon: Icons.location_city_rounded,
            color: const Color(0xFF0D9488),
            format: 'Summary & CSV',
            onTap: () => showAdminCoverageReportModal(context),
          ),

          _AdminReportCard(
            title: 'Defaulter & Dropout Surveillance',
            description:
                'Actionable line-list of children with missed routine doses for home-visitation routing.',
            icon: Icons.warning_amber_rounded,
            color: AppColors.error,
            format: 'Interactive Line-List',
            onTap: () => context.push('/admin/defaulters'),
          ),

          _AdminReportCard(
            title: 'BHW Performance & Catchment Report',
            description:
                'Field personnel deployment audit, account status, and assigned purok jurisdictions.',
            icon: Icons.medical_services_rounded,
            color: const Color(0xFF8B5CF6),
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
                                fontWeight: FontWeight.w800,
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
                              borderRadius: BorderRadius.circular(AppRadius.pill),
                            ),
                            child: Text(
                              format,
                              style: TextStyle(
                                fontSize: 10,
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
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              ProfileBanner(
                name: user.fullName,
                role: 'System Administrator',
                roleIcon: Icons.shield_outlined,
                subtitle: user.email ?? 'Healthcare Administrative Access',
                infoItems: [
                  ProfileInfoItem(
                    label: 'Administrative Contact',
                    value: user.contactNumber != null &&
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
                    label: 'Manage Barangay & Target Data',
                    subtitle:
                        'Configure catchment targets, puroks, and barangays',
                    onTap: () => context.push('/admin/barangay-data'),
                  ),
                  const Divider(height: 1, indent: 56),
                  QuickActionRow(
                    icon: Icons.assessment_outlined,
                    label: 'Generate & Export Reports',
                    subtitle: 'Export CSV data and monthly EPI summaries',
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
                    subtitle: 'Configure automated SMS reminder thresholds',
                    onTap: () => showNotificationSettingsDialog(context),
                  ),
                  const Divider(height: 1, indent: 56),
                  QuickActionRow(
                    icon: Icons.sms_outlined,
                    label: 'SMS Gateway Settings',
                    subtitle:
                        'Semaphore API key and outbound messaging quota',
                    onTap: () => showSmsSettingsDialog(context),
                  ),
                  const Divider(height: 1, indent: 56),
                  QuickActionRow(
                    icon: Icons.security_outlined,
                    label: 'Security Settings',
                    subtitle: 'Audit logs and access control policies',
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
                    subtitle: 'Update administrator account information',
                    onTap: () => showEditProfileSheet(context, ref, user),
                  ),
                  const Divider(height: 1, indent: 56),
                  QuickActionRow(
                    icon: Icons.lock_outline,
                    label: 'Change Password',
                    subtitle: 'Update administrative access credentials',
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
                    subtitle: 'Sign out of administrative session',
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
