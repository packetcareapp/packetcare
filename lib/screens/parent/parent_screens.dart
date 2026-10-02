import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../config/app_theme.dart';
import '../../config/constants.dart';
import '../../data/locations/location_data.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../services/immunization_schedule_service.dart';
import '../../widgets/admin_dialogs.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/layout_widgets.dart';
import '../../widgets/profile_dialogs.dart';

class ParentShell extends ConsumerWidget {
  const ParentShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppNavShell(
      navigationShell: navigationShell,
      items: const [
        AppNavItem(
          icon: Icons.home_outlined,
          activeIcon: Icons.home_rounded,
          label: 'Home',
        ),
        AppNavItem(
          icon: Icons.child_care_outlined,
          activeIcon: Icons.child_care,
          label: 'Children',
        ),
        AppNavItem(
          icon: Icons.notifications_outlined,
          activeIcon: Icons.notifications,
          label: 'Alerts',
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

class ParentDashboardScreen extends ConsumerWidget {
  const ParentDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).value;
    if (user == null) return const LoadingView();

    final childrenAsync = ref.watch(
      childrenProvider(ChildFilter(parentId: user.id)),
    );

    return childrenAsync.when(
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(message: e.toString()),
      data: (children) => _DashboardContent(user: user, children: children),
    );
  }
}

class _DashboardContent extends ConsumerStatefulWidget {
  const _DashboardContent({required this.user, required this.children});

  final AppUser user;
  final List<Child> children;

  @override
  ConsumerState<_DashboardContent> createState() => _DashboardContentState();
}

class _DashboardContentState extends ConsumerState<_DashboardContent> {
  String? _selectedChildId;

  Child? get _activeChild {
    if (widget.children.isEmpty) return null;
    return widget.children.firstWhere(
      (c) => c.id == _selectedChildId,
      orElse: () => widget.children.first,
    );
  }

  @override
  void initState() {
    super.initState();
    if (widget.children.isNotEmpty) {
      _selectedChildId = widget.children.first.id;
    }
  }

  @override
  void didUpdateWidget(covariant _DashboardContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.children.isNotEmpty &&
        !widget.children.any((c) => c.id == _selectedChildId)) {
      _selectedChildId = widget.children.first.id;
    }
  }

  @override
  Widget build(BuildContext context) {
    final dueCount = widget.children
        .where(
          (c) =>
              c.overallStatus == VaccineStatus.due ||
              c.overallStatus == VaccineStatus.overdue,
        )
        .length;
    final active = _activeChild;

    return HeroScrollPage(
      onRefresh: () async =>
          ref.invalidate(childrenProvider(ChildFilter(parentId: widget.user.id))),
      hero: ScreenHero(
        title: 'Hello, ${widget.user.fullName.split(' ').first}',
        subtitle:
            '${widget.user.barangayName ?? 'Barangay Puyat'} · ${widget.user.purokName ?? 'Purok'}',
        badge: 'PARENT PORTAL',
        trailing: IconButton(
          onPressed: () => context.push('/parent/notifications'),
          icon: const Icon(Icons.notifications_outlined, color: Colors.white),
        ),
        bottom: StatsBand(
          items: [
            StatItem(
              value: '${widget.children.length}',
              label: 'Children',
              icon: Icons.child_care_outlined,
            ),
            StatItem(
              value: '$dueCount',
              label: 'Needs review',
              color: dueCount > 0 ? AppColors.warning : AppColors.success,
              icon: Icons.vaccines_outlined,
            ),
            StatItem(
              value: widget.children.isEmpty
                  ? '—'
                  : (active?.overallStatus.label ?? '—'),
              label: 'Active status',
              icon: Icons.flag_outlined,
            ),
          ],
        ),
      ),
      children: [
        if (widget.children.isNotEmpty) ...[
          _ChildSelectorBar(
            children: widget.children,
            selectedChildId: active?.id,
            onSelected: (child) => setState(() => _selectedChildId = child.id),
            onAdd: () => context.push('/parent/register-child'),
          ),
          if (active != null) _ParentHeroBentoCard(child: active),
          if (active != null) _NextAppointmentCard(child: active),
        ] else ...[
          Container(
            margin: const EdgeInsets.symmetric(
              horizontal: AppSpacing.pageHorizontal,
              vertical: 12,
            ),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(AppRadius.xl),
              border: Border.all(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.child_care_rounded,
                    size: 40,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Welcome to Paket Care',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  'Register your child to track routine immunization schedules and receive clinical clinic alerts.',
                  style: Theme.of(context).textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 18),
                PrimaryButton(
                  label: 'Register First Child',
                  onPressed: () => context.push('/parent/register-child'),
                ),
              ],
            ),
          ),
        ],
        _BentoCareStrip(user: widget.user),
        const SizedBox(height: 8),
        if (dueCount > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AlertStrip(
              message:
                  '$dueCount child${dueCount > 1 ? 'ren need' : ' needs'} immunization review this period.',
              icon: Icons.warning_amber_rounded,
              color: AppColors.warning,
              bgColor: AppColors.warningLight,
              onTap: () {
                if (active != null) {
                  context.push('/parent/schedule/${active.id}');
                }
              },
            ),
          ),
        if (active != null) ...[
          const SectionHeader(
            title: 'Upcoming vaccinations',
            subtitle: 'Routine milestone appointments',
          ),
          _UpcomingSection(child: active),
          const SectionHeader(title: 'Immunization progress'),
          _ProgressSection(child: active),
        ],
        SectionHeader(
          title: 'My family',
          actionLabel: 'Add child',
          onAction: () => context.push('/parent/register-child'),
        ),
        if (widget.children.isEmpty)
          QuickActionRow(
            icon: Icons.person_add_outlined,
            label: 'Add your first child',
            subtitle: 'Create a profile and start tracking vaccines',
            onTap: () => context.push('/parent/register-child'),
          )
        else
          ...widget.children.map(
            (child) => ListRow(
              title: child.fullName,
              subtitle: '${child.ageLabel} · ${child.barangayName ?? ''}',
              trailing: StatusChip(status: child.overallStatus, compact: true),
              showAvatar: true,
              onTap: () => context.push('/parent/child/${child.id}'),
            ),
          ),
        const SectionHeader(title: 'Barangay services'),
        ActionGrid(
          actions: [
            ActionGridItem(
              icon: Icons.person_add_outlined,
              label: 'Add family member',
              onTap: () => context.push('/parent/register-child'),
            ),
            ActionGridItem(
              icon: Icons.calendar_today_outlined,
              label: 'Check schedule',
              onTap: () {
                if (active != null) {
                  context.push('/parent/schedule/${active.id}');
                }
              },
              color: AppColors.info,
            ),
          ],
        ),
      ],
    );
  }
}

class _ChildSelectorBar extends StatelessWidget {
  const _ChildSelectorBar({
    required this.children,
    required this.selectedChildId,
    required this.onSelected,
    required this.onAdd,
  });

  final List<Child> children;
  final String? selectedChildId;
  final ValueChanged<Child> onSelected;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.pageHorizontal,
        vertical: 8,
      ),
      child: Row(
        children: [
          for (final child in children) ...[
            Builder(
              builder: (ctx) {
                final isSelected = child.id == selectedChildId;
                final statusColor = child.overallStatus == VaccineStatus.completed
                    ? AppColors.success
                    : (child.overallStatus == VaccineStatus.overdue
                        ? AppColors.error
                        : AppColors.warning);

                return Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => onSelected(child),
                      borderRadius: BorderRadius.circular(20),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? (isDark
                                  ? AppColors.primary.withValues(alpha: 0.25)
                                  : AppColors.primaryLight)
                              : theme.colorScheme.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: isSelected
                                ? AppColors.primary
                                : theme.colorScheme.outlineVariant,
                            width: isSelected ? 1.8 : 1.0,
                          ),
                          boxShadow: isSelected
                              ? [
                                  BoxShadow(
                                    color: AppColors.primary
                                        .withValues(alpha: 0.15),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ]
                              : null,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? AppColors.primary
                                    : theme.colorScheme.surfaceContainerHighest,
                                shape: BoxShape.circle,
                              ),
                              child: Center(
                                child: Text(
                                  child.fullName.isNotEmpty
                                      ? child.fullName[0].toUpperCase()
                                      : 'B',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: isSelected
                                        ? Colors.white
                                        : theme.colorScheme.onSurface,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      child.fullName.split(' ').first,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: isSelected
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                        color: isSelected
                                            ? (isDark
                                                ? Colors.white
                                                : AppColors.primaryDark)
                                            : theme.colorScheme.onSurface,
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    Container(
                                      width: 6,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        color: statusColor,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                  ],
                                ),
                                Text(
                                  child.ageLabel,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
          InkWell(
            onTap: onAdd,
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: theme.colorScheme.outlineVariant,
                ),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.add_circle_outline,
                    size: 18,
                    color: AppColors.primary,
                  ),
                  SizedBox(width: 6),
                  Text(
                    'Add Child',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ParentHeroBentoCard extends ConsumerWidget {
  const _ParentHeroBentoCard({required this.child});
  final Child child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final schedulesAsync = ref.watch(schedulesProvider(child.id));
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return schedulesAsync.when(
      loading: () => const SizedBox(height: 160, child: LoadingView()),
      error: (_, _) => const SizedBox.shrink(),
      data: (schedules) {
        final progress = ImmunizationScheduleService.computeProgress(schedules);
        final completedCount =
            schedules.where((s) => s.status == VaccineStatus.completed).length;
        final totalCount = schedules.length;

        final nextDue = schedules
            .where((s) =>
                s.status == VaccineStatus.due ||
                s.status == VaccineStatus.overdue)
            .firstOrNull;
        final nextUpcoming = schedules
            .where((s) => s.status == VaccineStatus.upcoming)
            .firstOrNull;
        final nextTarget = nextDue ?? nextUpcoming;

        final isOverdue = nextTarget?.status == VaccineStatus.overdue;
        final isDue = nextTarget?.status == VaccineStatus.due;

        final countdownBadge = nextTarget == null
            ? 'Fully Immunized Child (FIC) 🎉'
            : (isOverdue
                ? '⚠️ ${nextTarget.vaccineName ?? "Dose"} Overdue'
                : (isDue
                    ? '🔔 ${nextTarget.vaccineName ?? "Dose"} Due this week'
                    : '⏳ Next: ${nextTarget.vaccineName ?? "Dose"} · ${DateFormat('MMM d').format(nextTarget.scheduledDate)}'));

        return Container(
          margin: const EdgeInsets.symmetric(
            horizontal: AppSpacing.pageHorizontal,
            vertical: 8,
          ),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isDark
                  ? [
                      const Color(0xFF132238),
                      const Color(0xFF101C30),
                    ]
                  : [
                      Colors.white,
                      const Color(0xFFF4F8FF),
                    ],
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: isDark
                  ? const Color(0xFF263C5D)
                  : AppColors.primaryMuted.withValues(alpha: 0.8),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary
                    .withValues(alpha: isDark ? 0.08 : 0.06),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    ProgressRing(
                      progress: progress,
                      size: 76,
                      label: '${progress.toInt()}%',
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  child.fullName,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.3,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              StatusChip(
                                status: child.overallStatus,
                                compact: true,
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${child.ageLabel} · $completedCount of $totalCount doses given',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: isOverdue
                                  ? (isDark
                                      ? AppColors.error.withValues(alpha: 0.2)
                                      : AppColors.errorLight)
                                  : (isDue
                                      ? (isDark
                                          ? AppColors.warning
                                              .withValues(alpha: 0.2)
                                          : AppColors.warningLight)
                                      : (isDark
                                          ? AppColors.primary
                                              .withValues(alpha: 0.2)
                                          : AppColors.primaryLight)),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              countdownBadge,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: isOverdue
                                    ? AppColors.error
                                    : (isDue
                                        ? AppColors.warning
                                        : AppColors.primaryDark),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(height: 1),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'DOH MILESTONE ROADMAP',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    InkWell(
                      onTap: () => context.push('/parent/child/${child.id}'),
                      child: const Row(
                        children: [
                          Text(
                            'Booklet Details',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                          SizedBox(width: 2),
                          Icon(
                            Icons.chevron_right,
                            size: 14,
                            color: AppColors.primary,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _buildMilestonePillTrack(schedules, isDark),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildMilestonePillTrack(
    List<ImmunizationSchedule> schedules,
    bool isDark,
  ) {
    const milestones = ['Birth', '6 Wks', '10 Wks', '14 Wks', '9 Mos', '12 Mos'];
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (int i = 0; i < milestones.length; i++) ...[
          Builder(
            builder: (ctx) {
              final label = milestones[i];
              final matches = schedules.where(
                (s) => (s.recommendedAge ?? '')
                    .toLowerCase()
                    .contains(label.toLowerCase().split(' ').first),
              );
              final hasCompleted = matches.isNotEmpty &&
                  matches.every((s) => s.status == VaccineStatus.completed);
              final hasDue = matches.any(
                (s) =>
                    s.status == VaccineStatus.due ||
                    s.status == VaccineStatus.overdue,
              );

              final color = hasCompleted
                  ? AppColors.success
                  : (hasDue
                      ? AppColors.warning
                      : (isDark ? Colors.white24 : Colors.black26));

              return Column(
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: hasCompleted
                          ? AppColors.success
                          : (hasDue
                              ? AppColors.warning.withValues(alpha: 0.2)
                              : Colors.transparent),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: color,
                        width: hasDue ? 2 : 1.5,
                      ),
                    ),
                    child: hasCompleted
                        ? const Icon(
                            Icons.check,
                            size: 14,
                            color: Colors.white,
                          )
                        : (hasDue
                            ? Center(
                                child: Container(
                                  width: 6,
                                  height: 6,
                                  decoration: const BoxDecoration(
                                    color: AppColors.warning,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              )
                            : null),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: hasDue || hasCompleted
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: hasCompleted
                          ? AppColors.success
                          : (hasDue
                              ? AppColors.warning
                              : (isDark ? Colors.white54 : Colors.black45)),
                    ),
                  ),
                ],
              );
            },
          ),
          if (i < milestones.length - 1)
            Expanded(
              child: Container(
                height: 1.5,
                margin: const EdgeInsets.symmetric(horizontal: 4),
                color: isDark ? Colors.white12 : Colors.black12,
              ),
            ),
        ],
      ],
    );
  }
}

class _BentoCareStrip extends StatelessWidget {
  const _BentoCareStrip({required this.user});
  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.pageHorizontal,
        vertical: 4,
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: theme.colorScheme.outlineVariant),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.local_hospital_outlined,
                          size: 18,
                          color: AppColors.primary,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.successLight,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'OPEN',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            color: AppColors.success,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    user.barangayName ?? 'Health Station',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Tue & Thu · 8am - 3pm',
                    style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: theme.colorScheme.outlineVariant),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: AppColors.success.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.support_agent_rounded,
                          size: 18,
                          color: AppColors.success,
                        ),
                      ),
                      const Spacer(),
                      InkWell(
                        onTap: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Calling Barangay Health Worker...'),
                              duration: Duration(seconds: 2),
                            ),
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: AppColors.success.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.call,
                            size: 14,
                            color: AppColors.success,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      InkWell(
                        onTap: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Opening SMS reminder to BHW...'),
                              duration: Duration(seconds: 2),
                            ),
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.chat_bubble_outline,
                            size: 14,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Barangay Health Worker',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Assigned field staff',
                    style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NextAppointmentCard extends ConsumerWidget {
  const _NextAppointmentCard({required this.child});
  final Child child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final schedulesAsync = ref.watch(schedulesProvider(child.id));

    return schedulesAsync.maybeWhen(
      data: (schedules) {
        if (schedules.isEmpty) return const SizedBox.shrink();
        final dueOrOverdue = schedules
            .where((s) =>
                s.status == VaccineStatus.due ||
                s.status == VaccineStatus.overdue)
            .firstOrNull;
        final target = dueOrOverdue ??
            schedules
                .where((s) => s.status == VaccineStatus.upcoming)
                .firstOrNull;
        if (target == null) return const SizedBox.shrink();

        final isOverdue = target.status == VaccineStatus.overdue;
        final isDue = target.status == VaccineStatus.due;
        final accentColor = isOverdue
            ? AppColors.error
            : (isDue ? AppColors.warning : AppColors.primary);
        final badgeText = isOverdue
            ? 'OVERDUE'
            : (isDue ? 'DUE THIS WEEK' : 'NEXT APPOINTMENT');

        return Container(
          margin: const EdgeInsets.symmetric(
            horizontal: AppSpacing.pageHorizontal,
            vertical: 8,
          ),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).brightness == Brightness.dark
                ? accentColor.withValues(alpha: 0.12)
                : accentColor.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(
              color: accentColor.withValues(alpha: 0.35),
              width: 1.5,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: accentColor,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Text(
                      badgeText,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  Text(
                    DateFormat('MMM d, yyyy').format(target.scheduledDate),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: accentColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                target.vaccineName ?? 'Vaccine Dose',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'For ${child.fullName} (${child.ageLabel}) · Recommended at ${target.recommendedAge ?? "schedule"}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(
                    Icons.location_on_outlined,
                    size: 16,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${child.barangayName ?? "Barangay"} Health Station · 8 AM - 3 PM',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    onPressed: () => context.push('/parent/child/${child.id}'),
                    child: const Text('View Card →'),
                  ),
                ],
              ),
            ],
          ),
        );
      },
      orElse: () => const SizedBox.shrink(),
    );
  }
}

class _UpcomingSection extends ConsumerWidget {
  const _UpcomingSection({required this.child});
  final Child child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final schedules = ref.watch(schedulesProvider(child.id));
    return schedules.when(
      data: (list) {
        final upcoming =
            list.where((s) => s.status == VaccineStatus.upcoming).take(3);
        if (upcoming.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: Text('All caught up!'),
          );
        }
        return Column(
          children: upcoming
              .map(
                (s) => ListRow(
                  title: s.vaccineName ?? '',
                  subtitle: DateFormat('MMM d, yyyy').format(s.scheduledDate),
                  trailing: StatusChip(status: s.status),
                ),
              )
              .toList(),
        );
      },
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(message: e.toString()),
    );
  }
}

class _ProgressSection extends ConsumerWidget {
  const _ProgressSection({required this.child});
  final Child child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final schedules = ref.watch(schedulesProvider(child.id));
    return schedules.when(
      data: (list) {
        final progress = ImmunizationScheduleService.computeProgress(list);
        return Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.pageHorizontal,
          ),
          child: AccentSection(
            child: Row(
              children: [
                ProgressRing(progress: progress, size: 90, label: 'Done'),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Overall Progress',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 10),
                      ProgressBar(progress: progress, height: 10),
                      const SizedBox(height: 8),
                      Text(
                        '${list.where((s) => s.status == VaccineStatus.completed).length} of ${list.length} vaccines completed',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
      loading: () => const SizedBox(),
      error: (_, _) => const SizedBox(),
    );
  }
}

class ParentChildListScreen extends ConsumerWidget {
  const ParentChildListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).value;
    if (user == null) return const LoadingView();

    final childrenAsync = ref.watch(
      childrenProvider(ChildFilter(parentId: user.id)),
    );

    return ShellTabPage(
      header: PageHeaderBar(
        title: 'My Family',
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Add family member',
            onPressed: () => context.push('/parent/register-child'),
          ),
        ],
      ),
      body: childrenAsync.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: e.toString()),
        data: (children) {
          if (children.isEmpty) {
            return EmptyState(
              message: 'No family members registered yet.',
              actionLabel: 'Add member',
              onAction: () => context.push('/parent/register-child'),
            );
          }
          return ListView.builder(
            itemCount: children.length,
            itemBuilder: (_, i) {
              final child = children[i];
              return ListRow(
                title: child.fullName,
                subtitle:
                    '${child.ageLabel} · ${child.barangayName}/${child.purokName}',
                trailing: StatusChip(
                  status: child.overallStatus,
                  compact: true,
                ),
                showAvatar: true,
                onTap: () => context.push('/parent/child/${child.id}'),
              );
            },
          );
        },
      ),
    );
  }
}

class RegisterChildScreen extends ConsumerStatefulWidget {
  const RegisterChildScreen({super.key, this.isBhw = false});

  final bool isBhw;

  @override
  ConsumerState<RegisterChildScreen> createState() =>
      _RegisterChildScreenState();
}

class _RegisterChildScreenState extends ConsumerState<RegisterChildScreen> {
  final _formKey = GlobalKey<FormState>();
  final _childFirstNameController = TextEditingController();
  final _childMiddleInitialController = TextEditingController();
  final _childLastNameController = TextEditingController();
  final _childSuffixController = TextEditingController();

  final _birthplaceController = TextEditingController();

  final _guardianFirstNameController = TextEditingController();
  final _guardianMiddleInitialController = TextEditingController();
  final _guardianLastNameController = TextEditingController();
  final _guardianSuffixController = TextEditingController();

  final _contactController = TextEditingController();

  DateTime? _dob;
  String _sex = 'Male';
  final String _barangayId = LocationData.defaultBarangayId;
  String? _purokId = 'purok-brgy-mun-carmen-puyat-1';
  String? _purokName = 'Purok 1';
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    final firstPurok =
        LocationData.puroksForBarangay(LocationData.defaultBarangayId)
            .firstOrNull;
    if (firstPurok != null) {
      _purokId = firstPurok.id;
      _purokName = firstPurok.name;
    }
  }

  String _calculateAgeString(DateTime dob) {
    final now = DateTime.now();
    if (dob.isAfter(now)) return 'Newborn';
    final days = now.difference(dob).inDays;
    if (days < 30) {
      return days <= 0 ? 'Newborn' : '$days days old';
    }
    final months = (now.year - dob.year) * 12 +
        now.month -
        dob.month -
        (now.day < dob.day ? 1 : 0);
    if (months < 12) {
      return '$months months old';
    }
    final years = months ~/ 12;
    final rem = months % 12;
    return rem > 0 ? '$years yr $rem mo old' : '$years yr old';
  }

  @override
  void dispose() {
    _childFirstNameController.dispose();
    _childMiddleInitialController.dispose();
    _childLastNameController.dispose();
    _childSuffixController.dispose();
    _birthplaceController.dispose();
    _guardianFirstNameController.dispose();
    _guardianMiddleInitialController.dispose();
    _guardianLastNameController.dispose();
    _guardianSuffixController.dispose();
    _contactController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _dob == null) return;
    if (_purokId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a Purok')),
      );
      return;
    }

    setState(() => _loading = true);
    final user = ref.read(authStateProvider).value!;
    final repo = ref.read(dataRepositoryProvider);
    final syncService = ref.read(syncServiceProvider);
    final vaccines = await repo.getVaccines();

    final childFullName = NameFieldsGroup.formatFullName(
      first: _childFirstNameController.text,
      middle: _childMiddleInitialController.text,
      last: _childLastNameController.text,
      suffix: _childSuffixController.text,
    );

    final guardianFullName = NameFieldsGroup.formatFullName(
      first: _guardianFirstNameController.text,
      middle: _guardianMiddleInitialController.text,
      last: _guardianLastNameController.text,
      suffix: _guardianSuffixController.text,
    );

    final child = Child(
      id: repo.generateId(),
      parentId: widget.isBhw ? null : user.id,
      registeredBy: user.id,
      fullName: childFullName,
      dateOfBirth: _dob!,
      sex: _sex,
      birthplace: _birthplaceController.text.trim().isNotEmpty
          ? _birthplaceController.text.trim()
          : null,
      barangayId: _barangayId,
      purokId: _purokId,
      barangayName: 'Barangay Puyat',
      purokName: _purokName ?? 'Purok 1',
      birthHistory: null, // Note removed per design
      guardianName:
          guardianFullName.isNotEmpty ? guardianFullName : null,
      contactNumber: _contactController.text.trim().isNotEmpty
          ? _contactController.text.trim()
          : null,
      createdAt: DateTime.now(),
    );

    // Save to repository (works online and offline seamlessly)
    await repo.registerChild(child: child, vaccines: vaccines);
    await syncService.saveChildOffline(child);

    // Trigger real-time push notification for schedule creation
    await repo.createNotification(
      userId: user.id,
      childId: child.id,
      title: 'Schedule Generated: ${child.fullName}',
      message:
          'Routine immunization schedule generated for ${child.fullName} in ${child.purokName ?? "Purok 1"}, Barangay Puyat.',
      type: NotificationType.system,
    );

    ref.invalidate(childrenProvider);
    ref.invalidate(coverageStatsProvider);
    ref.invalidate(defaultersProvider);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Resident record saved successfully.'),
          backgroundColor: AppColors.success,
        ),
      );
      context.pop();
    }
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(title: const Text('Add Family Member')),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    // Dynamic Gender/Name Preview Card
                    Container(
                      margin: const EdgeInsets.only(bottom: 20),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: isDark
                              ? [const Color(0xFF132238), const Color(0xFF1B2F4B)]
                              : [const Color(0xFFF0F6FF), const Color(0xFFE5EFFF)],
                        ),
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                        border: Border.all(
                          color: AppColors.primaryMuted.withValues(alpha: 0.8),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              color: (_sex == 'Male'
                                      ? AppColors.primary
                                      : const Color(0xFFEC4899))
                                  .withValues(alpha: 0.15),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: (_sex == 'Male'
                                    ? AppColors.primary
                                    : const Color(0xFFEC4899)),
                                width: 1.5,
                              ),
                            ),
                            child: Icon(
                              _sex == 'Male' ? Icons.boy : Icons.girl,
                              size: 32,
                              color: _sex == 'Male'
                                  ? AppColors.primary
                                  : const Color(0xFFEC4899),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: ListenableBuilder(
                              listenable: Listenable.merge([
                                _childFirstNameController,
                                _childMiddleInitialController,
                                _childLastNameController,
                                _childSuffixController,
                              ]),
                              builder: (context, _) {
                                final previewName = NameFieldsGroup.formatFullName(
                                  first: _childFirstNameController.text,
                                  middle: _childMiddleInitialController.text,
                                  last: _childLastNameController.text,
                                  suffix: _childSuffixController.text,
                                );
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      previewName.isEmpty
                                          ? 'Child Name Preview'
                                          : previewName,
                                      style: theme.textTheme.titleMedium
                                          ?.copyWith(fontWeight: FontWeight.w800),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      _dob == null
                                          ? 'Select date of birth below'
                                          : 'Calculated Age: ${_calculateAgeString(_dob!)}',
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: AppColors.primary,
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: (_sex == 'Male'
                                      ? AppColors.primary
                                      : const Color(0xFFEC4899))
                                  .withValues(alpha: 0.15),
                              borderRadius:
                                  BorderRadius.circular(AppRadius.pill),
                            ),
                            child: Text(
                              _sex.toUpperCase(),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: _sex == 'Male'
                                    ? AppColors.primary
                                    : const Color(0xFFEC4899),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // 1. Separated Child Name Fields
                    NameFieldsGroup(
                      firstNameController: _childFirstNameController,
                      middleInitialController: _childMiddleInitialController,
                      lastNameController: _childLastNameController,
                      suffixController: _childSuffixController,
                      sectionTitle: 'Child / Infant Civil Registry Name',
                    ),
                    const SizedBox(height: 18),

                    // Date of Birth Field
                    AppTextField(
                      label: 'Date of Birth',
                      readOnly: true,
                      controller: TextEditingController(
                        text: _dob != null
                            ? DateFormat('MMM d, yyyy').format(_dob!)
                            : '',
                      ),
                      prefixIcon: Icons.calendar_today_outlined,
                      hint: 'Tap to select birth date',
                      onTap: () async {
                        final date = await showDatePicker(
                          context: context,
                          initialDate: _dob ?? DateTime.now(),
                          firstDate: DateTime(2015),
                          lastDate: DateTime.now(),
                        );
                        if (date != null) setState(() => _dob = date);
                      },
                      validator: (_) => _dob == null ? 'Date of birth is required' : null,
                    ),
                    const SizedBox(height: 18),

                    // Sex Selection
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'SEX',
                          style: theme.textTheme.labelLarge,
                        ),
                        const SizedBox(height: 8),
                        SegmentedButton<String>(
                          segments: const [
                            ButtonSegment(
                              value: 'Male',
                              label: Text('Boy / Male'),
                              icon: Icon(Icons.boy, size: 20),
                            ),
                            ButtonSegment(
                              value: 'Female',
                              label: Text('Girl / Female'),
                              icon: Icon(Icons.girl, size: 20),
                            ),
                          ],
                          selected: {_sex},
                          onSelectionChanged: (val) {
                            setState(() => _sex = val.first);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // Birthplace
                    AppTextField(
                      label: 'Birthplace / Hospital',
                      controller: _birthplaceController,
                      hint: 'e.g. Carmen District Hospital / Home Birth',
                      prefixIcon: Icons.location_city_outlined,
                    ),
                    const SizedBox(height: 18),

                    // Catchment Station Information Card (Fixed Barangay Puyat)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: isDark
                            ? theme.colorScheme.surfaceContainerHigh
                            : const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                        border: Border.all(
                          color: AppColors.success.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.verified_outlined,
                            color: AppColors.success,
                            size: 22,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Barangay Puyat Health Station',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  'Municipality of Carmen · Assigned Health Station',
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
                    ),
                    const SizedBox(height: 18),

                    // Official 7 Puroks Dropdown Field
                    PurokDropdownField(
                      selectedPurokId: _purokId,
                      selectedPurokName: _purokName,
                      onChanged: (id, name) {
                        setState(() {
                          _purokId = id;
                          _purokName = name;
                        });
                      },
                    ),
                    const SizedBox(height: 20),

                    // 2. Separated Parent/Guardian Name Fields
                    NameFieldsGroup(
                      firstNameController: _guardianFirstNameController,
                      middleInitialController: _guardianMiddleInitialController,
                      lastNameController: _guardianLastNameController,
                      suffixController: _guardianSuffixController,
                      sectionTitle: 'Parent or Guardian Details',
                      showLivePreview: false,
                    ),
                    const SizedBox(height: 18),

                    // Advance Philippine Mobile Field
                    AdvancePhoneField(
                      controller: _contactController,
                      label: 'Parent Contact Number',
                      isRequired: false,
                      helperText:
                          'Primary contact number for automated SMS immunization reminders.',
                    ),
                    const SizedBox(height: 28),

                    // Primary Save Button (works both online and offline)
                    PrimaryButton(
                      label: 'Save Child Profile',
                      onPressed: () => _save(),
                      isLoading: _loading,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ChildDetailsScreen extends ConsumerWidget {
  const ChildDetailsScreen({
    super.key,
    required this.childId,
    this.showActions = true,
  });

  final String childId;
  final bool showActions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final childAsync = ref.watch(childProvider(childId));
    return Scaffold(
      appBar: AppPageHeader(
        title: 'Resident Information',
        actions: [
          childAsync.maybeWhen(
            data: (child) => child != null
                ? IconButton(
                    icon: const Icon(Icons.edit_outlined),
                    tooltip: 'Edit Details',
                    onPressed: () => showEditChildSheet(context, ref, child),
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
          return ChildDetailsBody(
            child: child,
            childId: childId,
            showActions: showActions,
          );
        },
      ),
    );
  }
}

class ChildDetailsBody extends ConsumerWidget {
  const ChildDetailsBody({
    super.key,
    required this.child,
    required this.childId,
    this.showActions = true,
  });

  final Child child;
  final String childId;
  final bool showActions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subtitle = [
      child.barangayName,
      child.purokName,
    ].where((s) => s != null && s.isNotEmpty).join(' · ');

    final schedulesAsync = ref.watch(schedulesProvider(childId));

    return ListView(
      children: [
        ProfileBanner(
          name: child.fullName,
          role: child.overallStatus.label,
          roleIcon: Icons.child_care,
          roleColor: child.overallStatus == VaccineStatus.completed
              ? AppColors.success
              : (child.overallStatus == VaccineStatus.overdue
                  ? AppColors.error
                  : AppColors.warning),
          subtitle: subtitle.isNotEmpty ? subtitle : child.ageLabel,
          infoItems: [
            ProfileInfoItem(
              label: 'Age',
              value: child.ageLabel,
              icon: Icons.cake_outlined,
            ),
            ProfileInfoItem(
              label: 'Sex',
              value: child.sex,
              icon: Icons.person_outline,
            ),
            ProfileInfoItem(
              label: 'Date of Birth',
              value: DateFormat('MMMM d, yyyy').format(child.dateOfBirth),
              icon: Icons.event_outlined,
            ),
            if (child.birthplace != null && child.birthplace!.isNotEmpty)
              ProfileInfoItem(
                label: 'Birthplace',
                value: child.birthplace!,
                icon: Icons.place_outlined,
              ),
          ],
        ),
        const SectionHeader(title: 'Household information'),
        SettingsGroupCard(
          children: [
            ListRow(
              title: 'Guardian',
              subtitle: child.guardianName ?? 'Not specified',
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.family_restroom_outlined,
                  color: AppColors.primary,
                  size: 20,
                ),
              ),
              showDivider: true,
            ),
            ListRow(
              title: 'Contact Phone',
              subtitle: child.contactNumber ?? 'No contact number',
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.phone_outlined,
                  color: AppColors.success,
                  size: 20,
                ),
              ),
              showDivider: false,
            ),
          ],
        ),
        const SectionHeader(title: 'Vaccination progress'),
        schedulesAsync.when(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorView(message: e.toString()),
          data: (schedules) {
            final progress = ImmunizationScheduleService.computeProgress(
              schedules,
            );
            final completed = schedules
                .where((s) => s.status == VaccineStatus.completed)
                .length;
            final due = schedules
                .where((s) => s.status == VaccineStatus.due)
                .length;
            final overdue = schedules
                .where((s) => s.status == VaccineStatus.overdue)
                .length;
            final upcoming = schedules
                .where((s) => s.status == VaccineStatus.upcoming)
                .length;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.pageHorizontal,
                    vertical: 8,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          StatusChip(status: child.overallStatus),
                          Text(
                            '${progress.toStringAsFixed(0)}% Completed',
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ProgressBar(progress: progress, height: 10),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.pageHorizontal,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: CompactCounter(
                          label: 'Completed',
                          count: completed,
                          color: AppColors.success,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: CompactCounter(
                          label: 'Due',
                          count: due,
                          color: AppColors.warning,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: CompactCounter(
                          label: 'Overdue',
                          count: overdue,
                          color: AppColors.error,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: CompactCounter(
                          label: 'Upcoming',
                          count: upcoming,
                        ),
                      ),
                    ],
                  ),
                ),
                const SectionHeader(
                  title: 'Immunization Milestones',
                  subtitle: 'ECCD clinical schedule & records',
                ),
                if (schedules.isEmpty)
                  const EmptyState(message: 'No schedule records found.')
                else
                  ..._buildMilestoneCards(context, schedules),
              ],
            );
          },
        ),
        const SizedBox(height: 32),
      ],
    );
  }

  List<Widget> _buildMilestoneCards(
    BuildContext context,
    List<ImmunizationSchedule> schedules,
  ) {
    final Map<String, List<ImmunizationSchedule>> groups = {};
    for (final s in schedules) {
      final key = s.recommendedAge ?? 'Routine';
      groups.putIfAbsent(key, () => []).add(s);
    }

    return groups.entries.map((entry) {
      final milestone = entry.key;
      final doses = entry.value;
      final allDone = doses.every((d) => d.status == VaccineStatus.completed);
      final hasOverdue = doses.any((d) => d.status == VaccineStatus.overdue);
      final hasDue = doses.any((d) => d.status == VaccineStatus.due);

      final statusColor = allDone
          ? AppColors.success
          : (hasOverdue
              ? AppColors.error
              : (hasDue ? AppColors.warning : AppColors.info));
      final statusLabel = allDone
          ? 'Completed'
          : (hasOverdue ? 'Overdue' : (hasDue ? 'Due' : 'Upcoming'));

      return Container(
        margin: const EdgeInsets.symmetric(
          horizontal: AppSpacing.pageHorizontal,
          vertical: 6,
        ),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(
            color: hasOverdue || hasDue
                ? statusColor.withValues(alpha: 0.5)
                : Theme.of(context).colorScheme.outlineVariant,
            width: hasOverdue || hasDue ? 1.5 : 1.0,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(
                        allDone
                            ? Icons.check_circle_rounded
                            : (hasOverdue
                                ? Icons.warning_rounded
                                : (hasDue
                                    ? Icons.schedule_rounded
                                    : Icons.radio_button_unchecked)),
                        color: statusColor,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        milestone.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      statusLabel,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: statusColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            ...doses.map(
              (s) => Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => _showVaccineDetailSheet(context, s, child),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      s.vaccineName ?? '',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                  const Icon(
                                    Icons.info_outline,
                                    size: 15,
                                    color: AppColors.primary,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                s.dateGiven != null
                                    ? 'Administered: ${DateFormat.yMMMd().format(s.dateGiven!)}'
                                    : 'Scheduled: ${DateFormat.yMMMd().format(s.scheduledDate)}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              if (s.remarks != null && s.remarks!.isNotEmpty)
                                Text(
                                  'Remarks: ${s.remarks}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Theme.of(context).colorScheme.outline,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        StatusChip(status: s.status, compact: true),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }).toList();
  }

  void _showVaccineDetailSheet(
    BuildContext context,
    ImmunizationSchedule s,
    Child child,
  ) {
    final theme = Theme.of(context);
    final isDone = s.status == VaccineStatus.completed;

    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          MediaQuery.of(ctx).padding.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: theme.colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDone
                        ? AppColors.successLight
                        : theme.colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(
                    isDone ? Icons.verified_rounded : Icons.vaccines_rounded,
                    color: isDone ? AppColors.success : AppColors.primary,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.vaccineName ?? 'Vaccine Dose',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'For ${child.fullName} · ${s.recommendedAge ?? "Routine"}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                StatusChip(status: s.status),
              ],
            ),
            const SizedBox(height: 18),
            SettingsGroupCard(
              children: [
                ListRow(
                  title: 'Target Milestone',
                  subtitle: s.recommendedAge ?? 'Routine EPI Schedule',
                  leading: const Icon(
                    Icons.event_note_outlined,
                    size: 20,
                    color: AppColors.primary,
                  ),
                  showDivider: true,
                ),
                ListRow(
                  title: 'Scheduled Date',
                  subtitle: DateFormat('EEEE, MMMM d, yyyy').format(s.scheduledDate),
                  leading: const Icon(
                    Icons.calendar_today_outlined,
                    size: 20,
                    color: AppColors.info,
                  ),
                  showDivider: s.dateGiven != null,
                ),
                if (s.dateGiven != null)
                  ListRow(
                    title: 'Date Administered',
                    subtitle: DateFormat('EEEE, MMMM d, yyyy').format(s.dateGiven!),
                    leading: const Icon(
                      Icons.check_circle_outlined,
                      size: 20,
                      color: AppColors.success,
                    ),
                    showDivider: s.remarks != null && s.remarks!.isNotEmpty,
                  ),
                if (s.remarks != null && s.remarks!.isNotEmpty)
                  ListRow(
                    title: 'Clinical Remarks',
                    subtitle: s.remarks!,
                    leading: const Icon(
                      Icons.note_alt_outlined,
                      size: 20,
                      color: AppColors.warning,
                    ),
                    showDivider: false,
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: theme.colorScheme.outlineVariant,
                ),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.health_and_safety_outlined,
                    color: AppColors.primary,
                    size: 20,
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Community Healthcare Protection',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Timely routine immunization helps safeguard infants against preventable childhood diseases.',
                          style: TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            PrimaryButton(
              label: 'Close Details',
              onPressed: () => Navigator.pop(ctx),
            ),
          ],
        ),
      ),
    );
  }
}

class ImmunizationScheduleScreen extends ConsumerWidget {
  const ImmunizationScheduleScreen({
    super.key,
    required this.childId,
    this.embedded = false,
  });

  final String childId;
  final bool embedded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final schedules = ref.watch(schedulesProvider(childId));
    final content = schedules.when(
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(message: e.toString()),
      data: (list) {
        if (list.isEmpty) {
          return const EmptyState(message: 'No schedule found.');
        }
        return ListView.builder(
          padding: const EdgeInsets.symmetric(vertical: 16),
          itemCount: list.length,
          itemBuilder: (_, i) {
            final s = list[i];
            return TimelineItem(
              title: s.vaccineName ?? '',
              subtitle:
                  'Recommended: ${DateFormat('MMM d, yyyy').format(s.scheduledDate)}',
              status: s.status,
              isFirst: i == 0,
              isLast: i == list.length - 1,
              dateGiven: s.dateGiven != null
                  ? DateFormat('MMM d, yyyy').format(s.dateGiven!)
                  : null,
            );
          },
        );
      },
    );

    if (embedded) {
      return ShellTabPage(
        header: const PageHeaderBar(title: 'Schedule'),
        body: content,
      );
    }

    return Scaffold(
      appBar: AppPageHeader(title: 'Immunization Schedule'),
      body: content,
    );
  }
}

class TrackProgressScreen extends ConsumerWidget {
  const TrackProgressScreen({super.key, required this.childId});

  final String childId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final schedules = ref.watch(schedulesProvider(childId));
    return Scaffold(
      appBar: AppBar(title: const Text('Immunization Progress')),
      body: schedules.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: e.toString()),
        data: (list) {
          final progress = ImmunizationScheduleService.computeProgress(list);
          final completed = list
              .where((s) => s.status == VaccineStatus.completed)
              .length;
          final pending = list
              .where((s) => s.status == VaccineStatus.upcoming)
              .length;
          final due = list.where((s) => s.status == VaccineStatus.due).length;
          final overdue = list
              .where((s) => s.status == VaccineStatus.overdue)
              .length;

          return ListView(
            children: [
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${progress.toStringAsFixed(0)}%',
                      style: Theme.of(context).textTheme.headlineLarge,
                    ),
                    const Text('Immunization Progress'),
                    const SizedBox(height: 12),
                    ProgressBar(progress: progress, height: 12),
                  ],
                ),
              ),
              Row(
                children: [
                  CompactCounter(
                    label: 'Completed',
                    count: completed,
                    color: AppColors.success,
                  ),
                  CompactCounter(label: 'Pending', count: pending),
                  CompactCounter(
                    label: 'Due',
                    count: due,
                    color: AppColors.warning,
                  ),
                  CompactCounter(
                    label: 'Overdue',
                    count: overdue,
                    color: AppColors.error,
                  ),
                ],
              ),
              const SectionHeader(title: 'Vaccine Status'),
              ...list.map(
                (s) => ListRow(
                  title: s.vaccineName ?? '',
                  subtitle: DateFormat('MMM d, yyyy').format(s.scheduledDate),
                  trailing: StatusChip(status: s.status),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class ParentNotificationsScreen extends ConsumerWidget {
  const ParentNotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).value;
    if (user == null) return const LoadingView();

    final notifs = ref.watch(notificationsProvider(user.id));
    return ShellTabPage(
      header: PageHeaderBar(
        title: 'Notifications',
        actions: [
          IconButton(
            icon: const Icon(Icons.add_alert_outlined),
            tooltip: 'Trigger Real-time Push',
            onPressed: () async {
              await ref.read(dataRepositoryProvider).createNotification(
                    userId: user.id,
                    title: '🔔 Routine EPI Push Alert',
                    message:
                        'Barangay Puyat Health Center reminder: Upcoming immunization schedule for children due this week.',
                    type: NotificationType.reminder,
                  );
              ref.invalidate(notificationsProvider(user.id));
            },
          ),
        ],
      ),
      body: notifs.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: e.toString()),
        data: (list) {
          if (list.isEmpty) {
            return const EmptyState(message: 'No notifications yet.');
          }
          return ListView.builder(
            itemCount: list.length,
            itemBuilder: (_, i) {
              final n = list[i];
              return ListRow(
                title: n.title,
                subtitle: n.message,
                leading: Icon(
                  n.isRead
                      ? Icons.notifications_none
                      : Icons.notifications_active,
                  color: n.isRead
                      ? Theme.of(context).colorScheme.onSurfaceVariant
                      : AppColors.primary,
                ),
                onTap: () async {
                  await ref
                      .read(dataRepositoryProvider)
                      .markNotificationRead(n.id);
                  ref.invalidate(notificationsProvider(user.id));
                  if (context.mounted && n.childId != null) {
                    context.push('/parent/schedule/${n.childId}');
                  }
                },
              );
            },
          );
        },
      ),
    );
  }
}

class ParentProfileScreen extends ConsumerWidget {
  const ParentProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).value;
    if (user == null) return const LoadingView();

    final children = ref.watch(
      childrenProvider(ChildFilter(parentId: user.id)),
    );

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
                role: 'Parent / Guardian',
                roleIcon: Icons.family_restroom,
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
                    label: 'Account / Email',
                    value: user.email ?? user.username ?? '-',
                    icon: Icons.email_outlined,
                  ),
                ],
              ),
              const SectionHeader(title: 'Registered Children'),
              children.when(
                data: (list) => list.isEmpty
                    ? const SettingsGroupCard(
                        children: [
                          Padding(
                            padding: EdgeInsets.all(20),
                            child: Center(
                              child: Text(
                                'No registered children linked to this account.',
                                style: TextStyle(fontSize: 14),
                              ),
                            ),
                          ),
                        ],
                      )
                    : SettingsGroupCard(
                        children: [
                          for (int i = 0; i < list.length; i++) ...[
                            if (i > 0) const Divider(height: 1, indent: 56),
                            Material(
                              color: Colors.transparent,
                              child: ListTile(
                                leading: CircleAvatar(
                                  backgroundColor:
                                      AppColors.primary.withValues(alpha: 0.12),
                                  child: const Icon(
                                    Icons.child_care,
                                    color: AppColors.primary,
                                  ),
                                ),
                                title: Text(
                                  list[i].fullName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                subtitle: Text(
                                  '${list[i].ageLabel} · ${list[i].sex}',
                                ),
                                trailing: StatusChip(
                                  status: list[i].overallStatus,
                                  compact: true,
                                ),
                                onTap: () =>
                                    context.push('/parent/child/${list[i].id}'),
                              ),
                            ),
                          ],
                        ],
                      ),
                loading: () => const LoadingView(),
                error: (_, _) => const SizedBox(),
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
                    subtitle:
                        'Update personal details and registered phone number',
                    onTap: () => showEditProfileSheet(context, ref, user),
                  ),
                  const Divider(height: 1, indent: 56),
                  QuickActionRow(
                    icon: Icons.lock_outline,
                    label: 'Change Password',
                    subtitle: 'Update your account login password',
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
                    subtitle: 'Sign out of your account on this device',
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

class ParentScheduleTabScreen extends ConsumerWidget {
  const ParentScheduleTabScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).value;
    if (user == null) return const LoadingView();

    final children = ref.watch(
      childrenProvider(ChildFilter(parentId: user.id)),
    );
    return children.when(
      loading: () => const ShellTabPage(
        header: PageHeaderBar(title: 'Schedule'),
        body: LoadingView(),
      ),
      error: (e, _) => ShellTabPage(
        header: const PageHeaderBar(title: 'Schedule'),
        body: ErrorView(message: e.toString()),
      ),
      data: (list) {
        if (list.isEmpty) {
          return const ShellTabPage(
            header: PageHeaderBar(title: 'Schedule'),
            body: EmptyState(message: 'Register a child to view schedule.'),
          );
        }
        return ImmunizationScheduleScreen(
          childId: list.first.id,
          embedded: true,
        );
      },
    );
  }
}
