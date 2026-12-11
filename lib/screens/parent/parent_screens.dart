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
import '../../services/pdf_report_generator.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/immunization_widgets.dart';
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
      onRefresh: () async {
        ref.invalidate(childrenProvider(ChildFilter(parentId: widget.user.id)));
        ref.invalidate(announcementsProvider(true));
        ref.invalidate(
          serviceRequestsProvider(
            ServiceRequestFilter(residentId: widget.user.id),
          ),
        );
      },
      hero: ScreenHero(
        title: 'Hello, ${widget.user.fullName.split(' ').first}',
        subtitle:
            '${widget.user.barangayName ?? 'Barangay Puyat'} · ${widget.user.purokName ?? 'Purok'}',
        badge: 'PARENT PORTAL',
        bottom: StatsBand(
          items: [
            StatItem(
              value: '${widget.children.length}',
              label: 'Children',
              icon: Icons.child_care_outlined,
              onTap: () => context.push('/parent/children'),
            ),
            StatItem(
              value: '$dueCount',
              label: 'Needs review',
              color: dueCount > 0 ? AppColors.warning : AppColors.success,
              icon: Icons.vaccines_outlined,
              onTap: () {
                if (active != null) {
                  context.push('/parent/child/${active.id}');
                } else if (widget.children.isNotEmpty) {
                  context.push('/parent/children');
                }
              },
            ),
          ],
        ),
      ),
      children: [
        const _BarangayPuyatAnnouncementsStrip(),
        if (widget.children.isNotEmpty) ...[
          _ChildSelectorBar(
            children: widget.children,
            selectedChildId: active?.id,
            onSelected: (child) => setState(() => _selectedChildId = child.id),
          ),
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
                const PacketCareLogoMark(size: 54),
                const SizedBox(height: 16),
                Text(
                  'Welcome to Packet Care',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  'Your Barangay Health Worker registers your child at the '
                  'health station. Once linked to your account, the child '
                  "appears here with their vaccination schedule.",
                  style: Theme.of(context).textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ],
        const SectionHeader(title: 'Services'),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.pageHorizontal,
          ),
          child: Row(
            children: [
              Expanded(
                child: _ParentServiceShortcut(
                  icon: Icons.assignment_turned_in_outlined,
                  label: 'Certificate',
                  color: AppColors.primary,
                  onTap: () => showSubmitServiceRequestSheet(
                    context,
                    user: widget.user,
                    children: widget.children,
                    initialType: ServiceRequestType.vaccineCertificate,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ParentServiceShortcut(
                  icon: Icons.medical_services_outlined,
                  label: 'Clinic',
                  color: AppColors.info,
                  onTap: () => showSubmitServiceRequestSheet(
                    context,
                    user: widget.user,
                    children: widget.children,
                    initialType: ServiceRequestType.clinicAppointment,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ParentServiceShortcut(
                  icon: Icons.home_repair_service_outlined,
                  label: 'Home visit',
                  color: AppColors.success,
                  onTap: () => showSubmitServiceRequestSheet(
                    context,
                    user: widget.user,
                    children: widget.children,
                    initialType: ServiceRequestType.homeVisit,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ParentServiceShortcut(
                  icon: Icons.medication_outlined,
                  label: 'Vitamins',
                  color: AppColors.warning,
                  onTap: () => showSubmitServiceRequestSheet(
                    context,
                    user: widget.user,
                    children: widget.children,
                    initialType: ServiceRequestType.supplyMedicine,
                  ),
                ),
              ),
            ],
          ),
        ),
        Material(
          color: Colors.transparent,
          child: ExpansionTile(
            title: const Text('More'),
            tilePadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.pageHorizontal,
            ),
            children: [
              _BentoCareStrip(user: widget.user),
              _ParentServiceRequestsSection(
                user: widget.user,
                children: widget.children,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ParentServiceShortcut extends StatelessWidget {
  const _ParentServiceShortcut({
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
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: SizedBox(
          height: 72,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 21),
              const SizedBox(height: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChildSelectorBar extends StatelessWidget {
  const _ChildSelectorBar({
    required this.children,
    required this.selectedChildId,
    required this.onSelected,
  });

  final List<Child> children;
  final String? selectedChildId;
  final ValueChanged<Child> onSelected;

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
                final statusColor =
                    child.overallStatus == VaccineStatus.completed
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
                                            ? FontWeight.w700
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
        ],
      ),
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
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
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
                              content: Text(
                                'Calling Barangay Health Worker...',
                              ),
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
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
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

class ParentChildListScreen extends ConsumerStatefulWidget {
  const ParentChildListScreen({super.key});

  @override
  ConsumerState<ParentChildListScreen> createState() =>
      _ParentChildListScreenState();
}

class _ParentChildListScreenState extends ConsumerState<ParentChildListScreen> {
  final _searchController = TextEditingController();
  VaccineStatus? _statusFilter;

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
      childrenProvider(ChildFilter(parentId: user.id)),
    );

    return ShellTabPage(
      header: PageHeaderBar(title: 'My Family'),
      body: childrenAsync.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(
          message: e.toString(),
          onRetry: () =>
              ref.invalidate(childrenProvider(ChildFilter(parentId: user.id))),
        ),
        data: (children) {
          if (children.isEmpty) {
            return EmptyState(
              title: 'No Registered Children',
              message:
                  'Ask your Barangay Health Worker to register your child and '
                  'link them to your account. You will then see their '
                  'immunization schedule here.',
            );
          }

          final query = _searchController.text.trim().toLowerCase();
          final filtered = children.where((child) {
            if (_statusFilter != null) {
              if (_statusFilter == VaccineStatus.due) {
                if (child.overallStatus != VaccineStatus.due &&
                    child.overallStatus != VaccineStatus.overdue) {
                  return false;
                }
              } else if (child.overallStatus != _statusFilter) {
                return false;
              }
            }
            if (query.isNotEmpty) {
              return child.fullName.toLowerCase().contains(query);
            }
            return true;
          }).toList();

          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(childrenProvider(ChildFilter(parentId: user.id)));
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                const SizedBox(height: 12),
                AppSearchBar(
                  controller: _searchController,
                  hint: 'Search children by name...',
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.pageHorizontal,
                  ),
                  child: Row(
                    children: [
                      FilterChip(
                        label: Text('All (${children.length})'),
                        selected: _statusFilter == null,
                        onSelected: (_) => setState(() => _statusFilter = null),
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        label: Text(
                          'Needs Review (${children.where((c) => c.overallStatus == VaccineStatus.due || c.overallStatus == VaccineStatus.overdue).length})',
                        ),
                        selected: _statusFilter == VaccineStatus.due,
                        selectedColor: AppColors.warningLight,
                        onSelected: (_) => setState(
                          () =>
                              _statusFilter = _statusFilter == VaccineStatus.due
                              ? null
                              : VaccineStatus.due,
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        label: Text(
                          'Completed (${children.where((c) => c.overallStatus == VaccineStatus.completed).length})',
                        ),
                        selected: _statusFilter == VaccineStatus.completed,
                        selectedColor: AppColors.successLight,
                        onSelected: (_) => setState(
                          () => _statusFilter =
                              _statusFilter == VaccineStatus.completed
                              ? null
                              : VaccineStatus.completed,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (filtered.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(32),
                    child: Center(
                      child: Text(
                        'No children matching current filter.',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  )
                else
                  ...filtered.map(
                    (child) => _ParentFamilyMemberCard(child: child),
                  ),
                const SizedBox(height: 24),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ParentFamilyMemberCard extends ConsumerWidget {
  const _ParentFamilyMemberCard({required this.child});
  final Child child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final schedulesAsync = ref.watch(schedulesProvider(child.id));

    return Container(
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.pageHorizontal,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF132238) : Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: isDark
              ? const Color(0xFF263C5D)
              : AppColors.primaryMuted.withValues(alpha: 0.8),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => context.push('/parent/child/${child.id}'),
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(
                      child.fullName.isNotEmpty
                          ? child.fullName[0].toUpperCase()
                          : 'C',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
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
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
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
                        '${child.ageLabel} · ${child.sex} · ${child.purokName ?? "Purok 1"}',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 6),
                      schedulesAsync.maybeWhen(
                        data: (schedules) {
                          final completed = schedules
                              .where((s) => s.status == VaccineStatus.completed)
                              .length;
                          return Text(
                            '$completed of ${schedules.length} doses administered',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color:
                                  completed == schedules.length &&
                                      schedules.isNotEmpty
                                  ? AppColors.success
                                  : theme.colorScheme.onSurfaceVariant,
                            ),
                          );
                        },
                        orElse: () => const SizedBox.shrink(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(
                  Icons.chevron_right,
                  color: AppColors.primary,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class RegisterChildScreen extends ConsumerStatefulWidget {
  const RegisterChildScreen({super.key});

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
  final _addressController = TextEditingController();
  final _motherNameController = TextEditingController();
  final _fatherNameController = TextEditingController();
  final _birthHeightController = TextEditingController();
  final _birthWeightController = TextEditingController();
  final _healthCenterController = TextEditingController(
    text: 'Barangay Puyat Health Station',
  );
  final _familyNumberController = TextEditingController();

  final _contactController = TextEditingController();

  /// Parent account that will see this child (view-only).
  String? _linkedParentId;

  DateTime? _dob;
  String _sex = 'Male';
  final String _barangayId = LocationData.defaultBarangayId;
  String? _purokId = 'purok-brgy-mun-carmen-puyat-1';
  String? _purokName = 'Purok 1';
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    final firstPurok = LocationData.puroksForBarangay(
      LocationData.defaultBarangayId,
    ).firstOrNull;
    if (firstPurok != null) {
      _purokId = firstPurok.id;
      _purokName = firstPurok.name;
    }
  }

  String? _validateMeasure(String? value, double min, double max) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null; // optional
    final n = double.tryParse(text);
    if (n == null) return 'Enter a number';
    if (n < min || n > max) return 'Check value ($min–$max)';
    return null;
  }

  String _calculateAgeString(DateTime dob) {
    final now = DateTime.now();
    if (dob.isAfter(now)) return 'Newborn';
    final days = now.difference(dob).inDays;
    if (days < 30) {
      return days <= 0 ? 'Newborn' : '$days days old';
    }
    final months =
        (now.year - dob.year) * 12 +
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
    _addressController.dispose();
    _motherNameController.dispose();
    _fatherNameController.dispose();
    _birthHeightController.dispose();
    _birthWeightController.dispose();
    _healthCenterController.dispose();
    _familyNumberController.dispose();
    _contactController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!validateFormWithWarning(context, _formKey)) return;
    if (_purokId == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Please select a Purok')));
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

    String? clean(TextEditingController c) =>
        c.text.trim().isEmpty ? null : c.text.trim();
    final motherName = clean(_motherNameController);
    final fatherName = clean(_fatherNameController);

    final child = Child(
      id: repo.generateId(),
      parentId: _linkedParentId,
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
      birthHistory: null,
      guardianName: motherName ?? fatherName,
      contactNumber: clean(_contactController),
      address: clean(_addressController),
      motherName: motherName,
      fatherName: fatherName,
      birthHeightCm: double.tryParse(_birthHeightController.text.trim()),
      birthWeightKg: double.tryParse(_birthWeightController.text.trim()),
      healthCenter: clean(_healthCenterController),
      familyNumber: clean(_familyNumberController),
      createdAt: DateTime.now(),
    );

    // Creates the child profile and initializes the immunization record.
    try {
      await repo.registerChild(child: child, vaccines: vaccines, actor: user);
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: AppColors.error,
          ),
        );
      }
      return;
    }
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
      appBar: AppBar(title: const Text('Register Child')),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: isDesktopLayout(context) ? double.infinity : 920,
            ),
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
                        color: isDark
                            ? const Color(0xFF132238)
                            : const Color(0xFFF0F6FF),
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
                              color:
                                  (_sex == 'Male'
                                          ? AppColors.primary
                                          : AppColors.female)
                                      .withValues(alpha: 0.15),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: (_sex == 'Male'
                                    ? AppColors.primary
                                    : AppColors.female),
                                width: 1.5,
                              ),
                            ),
                            child: Icon(
                              _sex == 'Male' ? Icons.boy : Icons.girl,
                              size: 32,
                              color: _sex == 'Male'
                                  ? AppColors.primary
                                  : AppColors.female,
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
                                final previewName =
                                    NameFieldsGroup.formatFullName(
                                      first: _childFirstNameController.text,
                                      middle:
                                          _childMiddleInitialController.text,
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
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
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
                              color:
                                  (_sex == 'Male'
                                          ? AppColors.primary
                                          : AppColors.female)
                                      .withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(
                                AppRadius.pill,
                              ),
                            ),
                            child: Text(
                              _sex.toUpperCase(),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: _sex == 'Male'
                                    ? AppColors.primary
                                    : AppColors.female,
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

                    // Child information
                    ResponsiveFormRow(
                      children: [
                        AppTextField(
                          label: 'Date of birth',
                          isRequired: true,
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
                          validator: (_) =>
                              _dob == null ? 'Date of birth is required' : null,
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text('Sex', style: theme.textTheme.labelLarge),
                                const RequiredMark(),
                              ],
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
                      ],
                    ),
                    const SizedBox(height: 18),
                    ResponsiveFormRow(
                      children: [
                        AppTextField(
                          label: 'Place of birth',
                          isRequired: true,
                          controller: _birthplaceController,
                          hint: 'e.g. Carmen District Hospital / Home Birth',
                          prefixIcon: Icons.location_city_outlined,
                        ),
                        AppTextField(
                          label: 'Address',
                          isRequired: true,
                          controller: _addressController,
                          hint: 'House no. / street, Purok, Barangay Puyat',
                          prefixIcon: Icons.home_outlined,
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    ResponsiveFormRow(
                      children: [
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
                                        color:
                                            theme.colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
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
                      ],
                    ),
                    const SizedBox(height: 22),
                    // Parent / birth information (Child Immunization Record header)
                    _FormSectionLabel('Parent / birth information'),
                    ResponsiveFormRow(
                      children: [
                        AppTextField(
                          label: "Mother's name",
                          controller: _motherNameController,
                          prefixIcon: Icons.woman_outlined,
                          validator: (_) =>
                              _motherNameController.text.trim().isEmpty &&
                                  _fatherNameController.text.trim().isEmpty
                              ? "Mother's or father's name is required"
                              : null,
                        ),
                        AppTextField(
                          label: "Father's name",
                          controller: _fatherNameController,
                          prefixIcon: Icons.man_outlined,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: AppTextField(
                            label: 'Birth height (cm)',
                            controller: _birthHeightController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            validator: (v) => _validateMeasure(v, 20, 70),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: AppTextField(
                            label: 'Birth weight (kg)',
                            controller: _birthWeightController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            validator: (v) => _validateMeasure(v, 0.3, 7),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    // Health center information
                    _FormSectionLabel('Health center information'),
                    ResponsiveFormRow(
                      children: [
                        AppTextField(
                          label: 'Health center',
                          isRequired: true,
                          controller: _healthCenterController,
                          prefixIcon: Icons.local_hospital_outlined,
                        ),
                        AppTextField(
                          label: 'Family no.',
                          controller: _familyNumberController,
                          prefixIcon: Icons.tag,
                          hint: 'Household / family number',
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    ResponsiveFormRow(
                      children: [
                        _ParentAccountPicker(
                          selectedId: _linkedParentId,
                          onChanged: (id) =>
                              setState(() => _linkedParentId = id),
                        ),
                        AdvancePhoneField(
                          controller: _contactController,
                          label: 'Parent Contact Number',
                          isRequired: false,
                          helperText:
                              'Primary contact number for automated SMS immunization reminders.',
                        ),
                      ],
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

class _FormSectionLabel extends StatelessWidget {
  const _FormSectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(
          text.toUpperCase(),
          style: Theme.of(context).textTheme.labelLarge,
        ),
      ),
    );
  }
}

/// Links the child to a registered parent account so the parent can view
/// the schedule. Optional: the BHW can link it later from the edit sheet.
class _ParentAccountPicker extends ConsumerWidget {
  const _ParentAccountPicker({
    required this.selectedId,
    required this.onChanged,
  });

  final String? selectedId;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final parents = ref.watch(usersProvider(UserRole.parent));
    final items = parents.valueOrNull ?? const <AppUser>[];
    return DropdownButtonFormField<String?>(
      initialValue: selectedId,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Linked parent account (view access)',
        prefixIcon: Icon(Icons.family_restroom_outlined),
        helperText: 'The parent sees this child in the app (view only).',
      ),
      items: [
        const DropdownMenuItem<String?>(
          value: null,
          child: Text('Not linked yet'),
        ),
        for (final p in items)
          DropdownMenuItem<String?>(
            value: p.id,
            child: Text(
              '${p.fullName}${p.contactNumber != null ? ' · ${p.contactNumber}' : ''}',
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: onChanged,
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
    final child = childAsync.valueOrNull;

    return Scaffold(
      appBar: AppPageHeader(
        title: 'Resident Information',
        actions: [
          if (child != null)
            IconButton(
              icon: const Icon(Icons.print_outlined),
              tooltip: 'Print Child Immunization Record',
              onPressed: () {
                PdfReportGenerator.exportChildImmunizationCard(
                  context,
                  child: child,
                  schedules: ref.read(schedulesProvider(childId)).valueOrNull,
                  vaccines: ref.read(vaccinesProvider).valueOrNull,
                );
              },
            ),
        ],
      ),
      body: ReadableWidth(
        child: childAsync.when(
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
        const SectionHeader(
          title: 'Schedule ng pagbibigay ng bakuna',
          subtitle: 'Visits based on date of birth · tap a mark for details',
        ),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.pageHorizontal,
          ),
          child: switch ((schedulesAsync, ref.watch(vaccinesProvider))) {
            (
              AsyncData(value: final schedules),
              AsyncData(value: final vaccines),
            ) =>
              ParentVisitScheduleGrid(
                child: child,
                schedules: schedules,
                vaccines: vaccines,
              ),
            (AsyncError(:final error), _) || (_, AsyncError(:final error)) =>
              ErrorView(message: error.toString()),
            _ => const LoadingView(),
          },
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
                  subtitle: 'Vaccine schedule',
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
                          fontWeight: FontWeight.w700,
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
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.outline,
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
                          fontWeight: FontWeight.w700,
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
                  subtitle: DateFormat('MMM d, yyyy').format(s.scheduledDate),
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
                    subtitle: DateFormat('MMM d, yyyy').format(s.dateGiven!),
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
                border: Border.all(color: theme.colorScheme.outlineVariant),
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
                    expand: true,
                  ),
                  CompactCounter(
                    label: 'Pending',
                    count: pending,
                    expand: true,
                  ),
                  CompactCounter(
                    label: 'Due',
                    count: due,
                    color: AppColors.warning,
                    expand: true,
                  ),
                  CompactCounter(
                    label: 'Overdue',
                    count: overdue,
                    color: AppColors.error,
                    expand: true,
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

class ParentNotificationsScreen extends ConsumerStatefulWidget {
  const ParentNotificationsScreen({super.key});

  @override
  ConsumerState<ParentNotificationsScreen> createState() =>
      _ParentNotificationsScreenState();
}

class _ParentNotificationsScreenState
    extends ConsumerState<ParentNotificationsScreen> {
  bool _unreadOnly = false;

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authStateProvider).value;
    if (user == null) return const LoadingView();

    final notifs = ref.watch(notificationsProvider(user.id));
    return ShellTabPage(
      header: PageHeaderBar(
        title: 'Alerts & Reminders',
        actions: [
          IconButton(
            icon: const Icon(Icons.done_all_rounded),
            tooltip: 'Mark All as Read',
            onPressed: () async {
              final list = notifs.valueOrNull ?? [];
              for (final n in list) {
                if (!n.isRead) {
                  await ref
                      .read(dataRepositoryProvider)
                      .markNotificationRead(n.id);
                }
              }
              ref.invalidate(notificationsProvider(user.id));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('All notifications marked as read.'),
                    duration: Duration(seconds: 2),
                  ),
                );
              }
            },
          ),
          IconButton(
            icon: const Icon(Icons.add_alert_outlined),
            tooltip: 'Send Test Push Alert',
            onPressed: () async {
              await ref
                  .read(dataRepositoryProvider)
                  .createNotification(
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
        error: (e, _) => ErrorView(
          message: e.toString(),
          onRetry: () => ref.invalidate(notificationsProvider(user.id)),
        ),
        data: (list) {
          final unreadCount = list.where((n) => !n.isRead).length;
          final displayed = _unreadOnly
              ? list.where((n) => !n.isRead).toList()
              : list;

          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(notificationsProvider(user.id));
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.pageHorizontal,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      FilterChip(
                        label: Text('All (${list.length})'),
                        selected: !_unreadOnly,
                        onSelected: (_) => setState(() => _unreadOnly = false),
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        label: Text('Unread ($unreadCount)'),
                        selected: _unreadOnly,
                        selectedColor: AppColors.primaryLight,
                        onSelected: (_) => setState(() => _unreadOnly = true),
                      ),
                    ],
                  ),
                ),
                if (displayed.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(40),
                    child: Center(
                      child: Text(
                        _unreadOnly
                            ? 'No unread notifications 🎉'
                            : 'No notifications yet.',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  )
                else
                  ...displayed.map((n) {
                    final (icon, iconColor) = _notifStyle(n.type);
                    return Container(
                      margin: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.pageHorizontal,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: n.isRead
                            ? Colors.transparent
                            : (Theme.of(context).brightness == Brightness.dark
                                  ? AppColors.primary.withValues(alpha: 0.12)
                                  : AppColors.primaryLight.withValues(
                                      alpha: 0.5,
                                    )),
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: n.isRead
                            ? null
                            : Border.all(
                                color: AppColors.primary.withValues(alpha: 0.2),
                              ),
                      ),
                      child: ListRow(
                        title: n.title,
                        subtitle: n.message,
                        leading: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: iconColor.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(icon, color: iconColor, size: 20),
                        ),
                        trailing: n.isRead
                            ? null
                            : Container(
                                width: 8,
                                height: 8,
                                decoration: const BoxDecoration(
                                  color: AppColors.primary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                        onTap: () async {
                          if (!n.isRead) {
                            await ref
                                .read(dataRepositoryProvider)
                                .markNotificationRead(n.id);
                            ref.invalidate(notificationsProvider(user.id));
                          }
                          if (context.mounted && n.childId != null) {
                            context.push('/parent/child/${n.childId}');
                          }
                        },
                      ),
                    );
                  }),
                const SizedBox(height: 24),
              ],
            ),
          );
        },
      ),
    );
  }

  (IconData, Color) _notifStyle(NotificationType type) {
    switch (type) {
      case NotificationType.due:
        return (Icons.schedule_rounded, AppColors.warning);
      case NotificationType.overdue:
        return (Icons.warning_amber_rounded, AppColors.error);
      case NotificationType.reminder:
        return (Icons.event_note_rounded, AppColors.info);
      case NotificationType.update:
        return (Icons.check_circle_outline, AppColors.success);
      case NotificationType.system:
        return (Icons.campaign_outlined, AppColors.primary);
    }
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
                    value:
                        user.contactNumber != null &&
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
                              child: InkWell(
                                onTap: () =>
                                    context.push('/parent/child/${list[i].id}'),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 12,
                                  ),
                                  child: Row(
                                    children: [
                                      CircleAvatar(
                                        backgroundColor: AppColors.primary
                                            .withValues(alpha: 0.12),
                                        child: const Icon(
                                          Icons.child_care,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              list[i].fullName,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 15,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${list[i].ageLabel} · ${list[i].sex}',
                                              style: TextStyle(
                                                fontSize: 13,
                                                color: Theme.of(
                                                  context,
                                                ).colorScheme.onSurfaceVariant,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      StatusChip(
                                        status: list[i].overallStatus,
                                        compact: true,
                                      ),
                                    ],
                                  ),
                                ),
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

// =============================================================================
// BARANGAY PUYAT ANNOUNCEMENTS & ADVISORIES COMPONENT
// =============================================================================

class _BarangayPuyatAnnouncementsStrip extends ConsumerWidget {
  const _BarangayPuyatAnnouncementsStrip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final announcementsAsync = ref.watch(announcementsProvider(true));

    return announcementsAsync.when(
      data: (list) {
        if (list.isEmpty) return const SizedBox.shrink();
        final visibleAnnouncements = list.take(2).toList();
        final urgent = list
            .where(
              (a) =>
                  a.priority == AnnouncementPriority.urgent ||
                  a.priority == AnnouncementPriority.emergency,
            )
            .firstOrNull;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (urgent != null) ...[
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.pageHorizontal,
                  vertical: 6,
                ),
                child: InkWell(
                  onTap: () => _showAnnouncementDialog(context, urgent),
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.errorLight,
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      border: Border.all(
                        color: AppColors.error.withValues(alpha: 0.4),
                        width: 1.5,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: const BoxDecoration(
                            color: AppColors.error,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.campaign,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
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
                                      'URGENT NOTICE',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    DateFormat(
                                      'MMM d',
                                    ).format(urgent.createdAt),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppColors.error,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                urgent.title,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF5A1015),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                urgent.content,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF7A1D24),
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right, color: AppColors.error),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            const SectionHeader(
              title: 'Barangay Puyat Advisories',
              subtitle: 'Health updates & clinic hours',
            ),
            SizedBox(
              height: 145,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.pageHorizontal,
                  vertical: 4,
                ),
                itemCount: visibleAnnouncements.length,
                separatorBuilder: (_, index) => const SizedBox(width: 12),
                itemBuilder: (ctx, i) {
                  final ann = visibleAnnouncements[i];
                  final isDark = Theme.of(ctx).brightness == Brightness.dark;
                  return InkWell(
                    onTap: () => _showAnnouncementDialog(ctx, ann),
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    child: Container(
                      width: 270,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF132238) : Colors.white,
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                        border: Border.all(
                          color: isDark
                              ? const Color(0xFF263C5D)
                              : AppColors.primaryMuted.withValues(alpha: 0.8),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                          ann.priority ==
                                              AnnouncementPriority.urgent
                                          ? AppColors.errorLight
                                          : (isDark
                                                ? AppColors.primary.withValues(
                                                    alpha: 0.25,
                                                  )
                                                : AppColors.primaryLight),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      ann.category.toUpperCase(),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color:
                                            ann.priority ==
                                                AnnouncementPriority.urgent
                                            ? AppColors.error
                                            : AppColors.primary,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                DateFormat('MMM d').format(ann.createdAt),
                                style: Theme.of(
                                  ctx,
                                ).textTheme.bodySmall?.copyWith(fontSize: 11),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            ann.title,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const Spacer(),
                          Row(
                            children: [
                              const Icon(
                                Icons.account_circle_outlined,
                                size: 13,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  ann.authorName,
                                  style: Theme.of(
                                    ctx,
                                  ).textTheme.bodySmall?.copyWith(fontSize: 11),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const Text(
                                'Read Details →',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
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

void _showAnnouncementDialog(BuildContext context, BarangayAnnouncement ann) {
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      actionsPadding: const EdgeInsets.all(16),
      title: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: ann.priority == AnnouncementPriority.urgent
                  ? AppColors.errorLight
                  : AppColors.primaryLight,
              shape: BoxShape.circle,
            ),
            child: Icon(
              ann.priority == AnnouncementPriority.urgent
                  ? Icons.warning_amber_rounded
                  : Icons.campaign_rounded,
              color: ann.priority == AnnouncementPriority.urgent
                  ? AppColors.error
                  : AppColors.primary,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: ann.priority == AnnouncementPriority.urgent
                        ? AppColors.error
                        : AppColors.primary,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    ann.category.toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  ann.title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.person_pin,
                  size: 14,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 4),
                Text(
                  'Posted by ${ann.authorName} · ${DateFormat.yMMMMd().format(ann.createdAt)}',
                  style: Theme.of(
                    ctx,
                  ).textTheme.bodySmall?.copyWith(fontSize: 11),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(),
            const SizedBox(height: 12),
            Text(
              ann.content,
              style: const TextStyle(fontSize: 14, height: 1.5),
            ),
          ],
        ),
      ),
      actions: [
        SecondaryButton(
          label: 'Close',
          onPressed: () => Navigator.of(ctx).pop(),
        ),
      ],
    ),
  );
}

// =============================================================================
// PARENT SERVICE REQUESTS SECTION & COMPONENTS
// =============================================================================

class _ParentServiceRequestsSection extends ConsumerWidget {
  const _ParentServiceRequestsSection({
    required this.user,
    required this.children,
  });

  final AppUser user;
  final List<Child> children;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final requestsAsync = ref.watch(
      serviceRequestsProvider(ServiceRequestFilter(residentId: user.id)),
    );

    return requestsAsync.when(
      data: (requests) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeader(
              title: 'Barangay Service Requests',
              subtitle: 'Vaccine records & clinic services',
              actionLabel: '+ New Request',
              onAction: () => showSubmitServiceRequestSheet(
                context,
                user: user,
                children: children,
              ),
            ),
            if (requests.isEmpty)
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
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.assignment_outlined,
                          color: AppColors.primary,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Need an Immunization Certificate?',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Request stamped certificates, consultations, or BHW home visits.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () => showSubmitServiceRequestSheet(
                          context,
                          user: user,
                          children: children,
                        ),
                        child: const Text('Request'),
                      ),
                    ],
                  ),
                ),
              )
            else
              ...requests.map(
                (req) => _ParentServiceRequestCard(
                  request: req,
                  onTap: () => _showRequestDetailSheet(context, req, ref),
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

class _ParentServiceRequestCard extends StatelessWidget {
  const _ParentServiceRequestCard({required this.request, required this.onTap});

  final ServiceRequest request;
  final VoidCallback onTap;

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

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.pageHorizontal,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF132238) : Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: isDark
              ? const Color(0xFF263C5D)
              : AppColors.primaryMuted.withValues(alpha: 0.8),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: Padding(
            padding: const EdgeInsets.all(16),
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
                        _iconForType(request.type),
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
                            request.type.label,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'Ref: ${request.referenceNumber}',
                            style: TextStyle(
                              fontSize: 11,
                              fontFamily: 'monospace',
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    RequestStatusBadge(status: request.status),
                  ],
                ),
                if (request.childName != null &&
                    request.childName!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(
                        Icons.child_care,
                        size: 14,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Child: ${request.childName}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 10),
                Text(
                  request.notes,
                  style: Theme.of(context).textTheme.bodySmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 12),
                RequestStatusStepper(
                  status: request.status,
                  rejectionReason: request.rejectionReason,
                ),
                if (request.status == RequestStatus.ready) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF0F2E1E)
                          : AppColors.successLight,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: AppColors.success.withValues(alpha: 0.4),
                      ),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.check_circle,
                          color: AppColors.success,
                          size: 18,
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Ready for pickup at Barangay Puyat Health Station!',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.success,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (request.staffNotes != null &&
                    request.staffNotes!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .colorScheme
                          .surfaceContainerHighest
                          .withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.info_outline,
                          size: 14,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Staff Note (${request.assignedStaffName ?? "BHW"}): "${request.staffNotes}"',
                            style: TextStyle(
                              fontSize: 11,
                              fontStyle: FontStyle.italic,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> showSubmitServiceRequestSheet(
  BuildContext context, {
  required AppUser user,
  required List<Child> children,
  Child? initialChild,
  ServiceRequestType? initialType,
}) {
  return showModalBottomSheet(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _SubmitServiceRequestSheet(
      user: user,
      children: children,
      initialChild: initialChild,
      initialType: initialType,
    ),
  );
}

class _SubmitServiceRequestSheet extends ConsumerStatefulWidget {
  const _SubmitServiceRequestSheet({
    required this.user,
    required this.children,
    this.initialChild,
    this.initialType,
  });

  final AppUser user;
  final List<Child> children;
  final Child? initialChild;
  final ServiceRequestType? initialType;

  @override
  ConsumerState<_SubmitServiceRequestSheet> createState() =>
      _SubmitServiceRequestSheetState();
}

class _SubmitServiceRequestSheetState
    extends ConsumerState<_SubmitServiceRequestSheet> {
  final _formKey = GlobalKey<FormState>();
  late ServiceRequestType _selectedType;
  Child? _selectedChild;
  late final TextEditingController _notesController;
  late final TextEditingController _contactController;
  String? _selectedPurokName;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _selectedType = widget.initialType ?? ServiceRequestType.vaccineCertificate;
    _selectedChild = widget.initialChild ?? widget.children.firstOrNull;
    _notesController = TextEditingController();
    _contactController = TextEditingController(
      text: widget.user.contactNumber ?? '',
    );
    _selectedPurokName = widget.user.purokName ?? 'Purok 1';
  }

  String? _formError;

  @override
  void dispose() {
    _notesController.dispose();
    _contactController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final missing = validateFormInline(_formKey);
    setState(() => _formError = missing);
    if (missing != null) return;

    setState(() => _isSubmitting = true);
    try {
      final req = await ref
          .read(dataRepositoryProvider)
          .createServiceRequest(
            residentId: widget.user.id,
            residentName: widget.user.fullName,
            contactNumber: _contactController.text.trim(),
            purokName: _selectedPurokName,
            childId: _selectedChild?.id,
            childName: _selectedChild?.fullName,
            type: _selectedType,
            notes: _notesController.text.trim(),
          );

      ref.invalidate(
        serviceRequestsProvider(
          ServiceRequestFilter(residentId: widget.user.id),
        ),
      );

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Request submitted! Reference: ${req.referenceNumber}',
            ),
            backgroundColor: AppColors.success,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to submit request: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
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
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.add_task,
                        color: AppColors.primary,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Submit Service Request',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'Barangay Puyat Community Health Services',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                const Text(
                  'REQUEST TYPE',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: ServiceRequestType.values.map((type) {
                    final selected = _selectedType == type;
                    return ChoiceChip(
                      label: Text(type.label),
                      selected: selected,
                      selectedColor: isDark
                          ? AppColors.primary.withValues(alpha: 0.35)
                          : AppColors.primaryLight,
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: selected
                            ? (isDark ? Colors.white : AppColors.primaryDark)
                            : null,
                      ),
                      onSelected: (_) => setState(() => _selectedType = type),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                if (widget.children.isNotEmpty) ...[
                  const Text(
                    'CHILD / FAMILY MEMBER',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<Child?>(
                    initialValue: _selectedChild,
                    decoration: InputDecoration(
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                    ),
                    items: [
                      const DropdownMenuItem<Child?>(
                        value: null,
                        child: Text('General / Myself (No specific child)'),
                      ),
                      ...widget.children.map(
                        (c) => DropdownMenuItem<Child?>(
                          value: c,
                          child: Text('${c.fullName} (${c.ageLabel})'),
                        ),
                      ),
                    ],
                    onChanged: (val) => setState(() => _selectedChild = val),
                  ),
                  const SizedBox(height: 16),
                ],
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'PUROK',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 8),
                          DropdownButtonFormField<String>(
                            initialValue: _selectedPurokName,
                            decoration: InputDecoration(
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(
                                  AppRadius.md,
                                ),
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 12,
                              ),
                            ),
                            items: PuyatPuroks.list
                                .map(
                                  (p) => DropdownMenuItem(
                                    value: p.name,
                                    child: Text(p.name),
                                  ),
                                )
                                .toList(),
                            onChanged: (val) =>
                                setState(() => _selectedPurokName = val),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'CONTACT NUMBER',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _contactController,
                            keyboardType: TextInputType.phone,
                            decoration: InputDecoration(
                              hintText: '09xxxxxxxxx',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(
                                  AppRadius.md,
                                ),
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  'REQUEST DETAILS & PURPOSE',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _notesController,
                  maxLines: 3,
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Please describe your request purpose'
                      : null,
                  decoration: InputDecoration(
                    hintText:
                        'e.g. Requesting official immunization certificate for school registration, or scheduling catch-up dose...',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    contentPadding: const EdgeInsets.all(12),
                  ),
                ),
                const SizedBox(height: 20),
                PrimaryButton(
                  label: 'Submit Request',
                  isLoading: _isSubmitting,
                  onPressed: _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

void _showRequestDetailSheet(
  BuildContext context,
  ServiceRequest req,
  WidgetRef ref,
) {
  final isDark = Theme.of(context).brightness == Brightness.dark;

  showModalBottomSheet(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => Container(
      decoration: BoxDecoration(
        color: Theme.of(ctx).scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadius.xxl),
        ),
      ),
      padding: const EdgeInsets.all(AppSpacing.pageHorizontal),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Theme.of(ctx).colorScheme.outlineVariant,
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
                        req.type.label,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'Ref: ${req.referenceNumber}',
                        style: TextStyle(
                          fontSize: 12,
                          fontFamily: 'monospace',
                          color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  RequestStatusBadge(status: req.status),
                ],
              ),
              const SizedBox(height: 16),
              RequestStatusStepper(
                status: req.status,
                rejectionReason: req.rejectionReason,
              ),
              const SizedBox(height: 16),
              const Divider(),
              const SizedBox(height: 12),
              _DetailRow(
                label: 'Resident',
                value: '${req.residentName} (${req.purokName ?? "Purok"})',
              ),
              if (req.childName != null)
                _DetailRow(label: 'Child', value: req.childName!),
              if (req.contactNumber != null)
                _DetailRow(label: 'Contact', value: req.contactNumber!),
              _DetailRow(
                label: 'Submitted Date',
                value: DateFormat.yMMMMd().add_jm().format(req.submissionDate),
              ),
              if (req.assignedStaffName != null)
                _DetailRow(
                  label: 'Assigned BHW',
                  value: req.assignedStaffName!,
                ),
              const SizedBox(height: 12),
              const Text(
                'Resident Notes',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF132238)
                      : Theme.of(ctx).colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(req.notes),
              ),
              if (req.staffNotes != null && req.staffNotes!.isNotEmpty) ...[
                const SizedBox(height: 12),
                const Text(
                  'Staff Updates & Instructions',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF132238)
                        : AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Text(req.staffNotes!),
                ),
              ],
              const SizedBox(height: 20),
              if (req.status == RequestStatus.submitted) ...[
                DestructiveButton(
                  label: 'Cancel Request',
                  onPressed: () async {
                    await ref
                        .read(dataRepositoryProvider)
                        .updateServiceRequestStatus(
                          requestId: req.id,
                          newStatus: RequestStatus.rejected,
                          rejectionReason: 'Cancelled by resident',
                        );
                    ref.invalidate(
                      serviceRequestsProvider(
                        ServiceRequestFilter(residentId: req.residentId),
                      ),
                    );
                    if (ctx.mounted) Navigator.of(ctx).pop();
                  },
                ),
                const SizedBox(height: 10),
              ],
              SecondaryButton(
                label: 'Close',
                onPressed: () => Navigator.of(ctx).pop(),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
