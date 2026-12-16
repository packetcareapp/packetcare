import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../config/app_theme.dart';
import '../../config/constants.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/data_tables.dart';
import '../../widgets/immunization_widgets.dart';
import '../../widgets/layout_widgets.dart';
import '../../widgets/profile_dialogs.dart';

// =============================================================================
// NURSE MODULE — vaccination administration
//
// Workflow (spec §3):
//   1. Search for and open the registered child.
//   2. Open the child's immunization record.
//   3. Select the vaccine and dose administered.
//   4. Enter the actual vaccination date.
//   5. Add remarks when necessary.
//   6. Save, then check that the immunization history is updated.
// =============================================================================

class NurseShell extends StatelessWidget {
  const NurseShell({super.key, required this.navigationShell});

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
          icon: Icons.person_outline,
          activeIcon: Icons.person,
          label: 'Profile',
        ),
      ],
    );
  }
}

String friendlyError(Object e) {
  final raw = e
      .toString()
      .replaceFirst('Exception: ', '')
      .replaceFirst('Bad state: ', '');

  if (raw.contains('Vaccination date cannot be in the future')) {
    return 'The vaccination date cannot be in the future.';
  }
  if (raw.contains('Vaccination date cannot be before date of birth')) {
    return "The vaccination date cannot be before the child's date of birth.";
  }

  return raw;
}

/// Home: children who need a dose now (due/overdue) plus quick search.
class NurseDashboardScreen extends ConsumerWidget {
  const NurseDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).value;
    final childrenAsync = ref.watch(
      childrenProvider(ChildFilter(barangayId: user?.barangayId)),
    );

    return ShellTabPage(
      header: PageHeaderBar(
        title: 'Vaccination desk',
        subtitle: user?.barangayName ?? 'Barangay Puyat Health Station',
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            tooltip: 'Search child',
            onPressed: () => context.push('/nurse/search'),
          ),
        ],
      ),
      body: childrenAsync.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: e.toString()),
        data: (children) {
          final needsDose =
              children
                  .where(
                    (c) =>
                        c.overallStatus == VaccineStatus.overdue ||
                        c.overallStatus == VaccineStatus.due,
                  )
                  .toList()
                ..sort((a, b) {
                  // Overdue first, then due.
                  final pa = a.overallStatus == VaccineStatus.overdue ? 0 : 1;
                  final pb = b.overallStatus == VaccineStatus.overdue ? 0 : 1;
                  return pa.compareTo(pb);
                });
          final overdue = needsDose
              .where((c) => c.overallStatus == VaccineStatus.overdue)
              .length;

          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(childrenProvider),
            child: ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: _NurseStatTile(
                          label: 'Overdue',
                          value: '$overdue',
                          color: AppColors.error,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _NurseStatTile(
                          label: 'Due now',
                          value: '${needsDose.length - overdue}',
                          color: AppColors.warning,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _NurseStatTile(
                          label: 'Registered',
                          value: '${children.length}',
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: PrimaryButton(
                    label: 'Record a vaccination',
                    onPressed: () => context.push('/nurse/record-vaccination'),
                  ),
                ),
                const SectionHeader(
                  title: 'Needs a dose',
                  subtitle: 'Children with due or overdue vaccines',
                ),
                if (needsDose.isEmpty)
                  const EmptyState(
                    icon: Icons.verified_outlined,
                    message: 'No child has a due or overdue vaccine right now.',
                  )
                else
                  ...needsDose.map(
                    (c) => ListRow(
                      title: c.fullName,
                      subtitle:
                          '${c.ageLabel} · ${c.purokName ?? c.barangayName ?? ''}',
                      trailing: StatusChip(status: c.overallStatus),
                      onTap: () => context.push('/nurse/child/${c.id}'),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _NurseStatTile extends StatelessWidget {
  const _NurseStatTile({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          Text(
            label,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

/// All registered children, searchable by name.
class NurseChildrenListScreen extends ConsumerStatefulWidget {
  const NurseChildrenListScreen({super.key});

  @override
  ConsumerState<NurseChildrenListScreen> createState() =>
      _NurseChildrenListScreenState();
}

class _NurseChildrenListScreenState
    extends ConsumerState<NurseChildrenListScreen> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authStateProvider).value;
    final childrenAsync = ref.watch(
      childrenProvider(ChildFilter(barangayId: user?.barangayId)),
    );
    return ShellTabPage(
      header: const PageHeaderBar(title: 'Children'),
      body: Column(
        children: [
          const SizedBox(height: 12),
          AppSearchBar(
            controller: _search,
            hint: 'Search child by name...',
            onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: childrenAsync.when(
              loading: () => const LoadingView(),
              error: (e, _) => ErrorView(message: e.toString()),
              data: (list) {
                final filtered = _query.isEmpty
                    ? list
                    : list
                          .where(
                            (c) => c.fullName.toLowerCase().contains(_query),
                          )
                          .toList();
                if (filtered.isEmpty) {
                  return const EmptyState(message: 'No matching child found.');
                }
                if (isDesktopLayout(context)) {
                  return ChildRecordsTable(
                    children: filtered,
                    onOpen: (c) => context.push('/nurse/child/${c.id}'),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.only(bottom: 24),
                  itemCount: filtered.length,
                  itemBuilder: (_, i) {
                    final c = filtered[i];
                    return ListRow(
                      title: c.fullName,
                      subtitle:
                          'Born ${DateFormat.yMMMd().format(c.dateOfBirth)} · ${c.ageLabel}',
                      trailing: StatusChip(status: c.overallStatus),
                      onTap: () => context.push('/nurse/child/${c.id}'),
                    );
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

/// The child's immunization record (DOB-based card). Tapping a dose records,
/// corrects, reverses or reschedules it.
class NurseChildRecordScreen extends ConsumerWidget {
  const NurseChildRecordScreen({super.key, required this.childId});

  final String childId;

  void _refresh(WidgetRef ref) {
    ref.invalidate(schedulesProvider(childId));
    ref.invalidate(amendmentsProvider(childId));
    ref.invalidate(childProvider(childId));
    ref.invalidate(childrenProvider);
    ref.invalidate(coverageStatsProvider);
    ref.invalidate(defaultersProvider);
  }

  void _showSnack(BuildContext context, String msg, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: error ? AppColors.error : null,
      ),
    );
  }

  void _onDoseTap(
    BuildContext context,
    WidgetRef ref,
    Child child,
    ImmunizationSchedule s,
  ) {
    final completed = s.status == VaccineStatus.completed;
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.vaccineName ?? 'Vaccine dose',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                completed
                    ? 'Given ${s.dateGiven != null ? DateFormat.yMMMd().format(s.dateGiven!) : ''}'
                          '${s.remarks != null && s.remarks!.isNotEmpty ? '\nRemarks: ${s.remarks}' : ''}'
                    : 'Scheduled ${DateFormat.yMMMd().format(s.scheduledDate)} · ${s.status.label}',
                style: TextStyle(
                  fontSize: 13,
                  color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              if (completed) ...[
                ListTile(
                  leading: const Icon(
                    Icons.edit_calendar_outlined,
                    color: AppColors.primary,
                  ),
                  title: const Text('Correct date or remarks'),
                  subtitle: const Text('Saved to the audit trail'),
                  onTap: () {
                    Navigator.pop(ctx);
                    _showCorrectionDialog(context, ref, child, s);
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.undo_rounded,
                    color: AppColors.error,
                  ),
                  title: const Text('Reverse entry (not given)'),
                  subtitle: const Text('Voids the entry. Nothing is deleted.'),
                  onTap: () {
                    Navigator.pop(ctx);
                    _showReversalDialog(context, ref, child, s);
                  },
                ),
              ] else ...[
                ListTile(
                  leading: const Icon(
                    Icons.vaccines_outlined,
                    color: AppColors.success,
                  ),
                  title: const Text('Record this dose'),
                  onTap: () {
                    Navigator.pop(ctx);
                    context.push(
                      '/nurse/record-vaccination?childId=${child.id}&vaccineId=${s.vaccineId}',
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.calendar_month_outlined,
                    color: AppColors.primary,
                  ),
                  title: const Text('Set return date'),
                  subtitle: const Text('Reschedule this dose'),
                  onTap: () async {
                    Navigator.pop(ctx);
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: s.scheduledDate.isBefore(DateTime.now())
                          ? DateTime.now()
                          : s.scheduledDate,
                      firstDate: child.dateOfBirth,
                      lastDate: DateTime.now().add(const Duration(days: 730)),
                    );
                    if (picked == null) return;
                    try {
                      await ref
                          .read(dataRepositoryProvider)
                          .rescheduleDose(
                            schedule: s,
                            newDate: picked,
                            actor: ref.read(authStateProvider).value!,
                          );
                      _refresh(ref);
                      if (context.mounted) {
                        _showSnack(
                          context,
                          'Return date set to ${DateFormat.yMMMd().format(picked)}',
                        );
                      }
                    } catch (e) {
                      if (context.mounted) {
                        _showSnack(context, friendlyError(e), error: true);
                      }
                    }
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _showCorrectionDialog(
    BuildContext context,
    WidgetRef ref,
    Child child,
    ImmunizationSchedule s,
  ) {
    DateTime dateGiven = s.dateGiven ?? DateTime.now();
    final remarksController = TextEditingController(text: s.remarks ?? '');
    final reasonController = TextEditingController();
    String? error;
    bool saving = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text('Correct ${s.vaccineName}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (error != null) ...[
                  Text(error!, style: const TextStyle(color: AppColors.error)),
                  const SizedBox(height: 10),
                ],
                AppTextField(
                  label: 'Petsa ng bakuna (date given)',
                  readOnly: true,
                  controller: TextEditingController(
                    text: DateFormat.yMMMd().format(dateGiven),
                  ),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: dateGiven,
                      firstDate: child.dateOfBirth,
                      lastDate: DateTime.now(),
                    );
                    if (picked != null) setDlg(() => dateGiven = picked);
                  },
                ),
                const SizedBox(height: 12),
                AppTextField(
                  label: 'Remarks',
                  controller: remarksController,
                  maxLines: 2,
                ),
                const SizedBox(height: 12),
                AppTextField(
                  label: 'Reason for correction (required)',
                  controller: reasonController,
                  maxLines: 2,
                  hint: 'e.g. Wrong date encoded from paper card',
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      setDlg(() {
                        saving = true;
                        error = null;
                      });
                      try {
                        await ref
                            .read(dataRepositoryProvider)
                            .updateVaccinationRecord(
                              childId: child.id,
                              scheduleId: s.id,
                              dateGiven: dateGiven,
                              remarks: remarksController.text.trim(),
                              reason: reasonController.text,
                              actor: ref.read(authStateProvider).value!,
                            );
                        _refresh(ref);
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (context.mounted) {
                          _showSnack(context, 'Correction saved to the record');
                        }
                      } catch (e) {
                        setDlg(() {
                          error = friendlyError(e);
                          saving = false;
                        });
                      }
                    },
              child: const Text('Save correction'),
            ),
          ],
        ),
      ),
    );
  }

  void _showReversalDialog(
    BuildContext context,
    WidgetRef ref,
    Child child,
    ImmunizationSchedule s,
  ) {
    const reasons = [
      'Data entry error / wrong child',
      'Incorrect vaccine or dose recorded',
      'Dose deferred / not actually administered',
      'Other reason',
    ];
    String selected = reasons.first;
    final otherController = TextEditingController();
    String? error;
    bool saving = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Reverse vaccination entry'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${s.vaccineName} for ${child.fullName} will go back to '
                  'pending. The original entry is kept and marked as voided '
                  'in the audit trail.',
                ),
                const SizedBox(height: 14),
                if (error != null) ...[
                  Text(error!, style: const TextStyle(color: AppColors.error)),
                  const SizedBox(height: 10),
                ],
                DropdownButtonFormField<String>(
                  initialValue: selected,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Reason'),
                  items: [
                    for (final r in reasons)
                      DropdownMenuItem(value: r, child: Text(r)),
                  ],
                  onChanged: (v) => setDlg(() => selected = v ?? selected),
                ),
                if (selected == 'Other reason') ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: otherController,
                    decoration: const InputDecoration(
                      labelText: 'Specify reason',
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.error),
              onPressed: saving
                  ? null
                  : () async {
                      setDlg(() {
                        saving = true;
                        error = null;
                      });
                      try {
                        await ref
                            .read(dataRepositoryProvider)
                            .revertVaccination(
                              childId: child.id,
                              scheduleId: s.id,
                              reason: selected == 'Other reason'
                                  ? otherController.text
                                  : selected,
                              actor: ref.read(authStateProvider).value!,
                            );
                        _refresh(ref);
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (context.mounted) {
                          _showSnack(context, 'Entry reversed and audited');
                        }
                      } catch (e) {
                        setDlg(() {
                          error = friendlyError(e);
                          saving = false;
                        });
                      }
                    },
              child: const Text('Reverse entry'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final childAsync = ref.watch(childProvider(childId));
    final schedulesAsync = ref.watch(schedulesProvider(childId));
    final vaccinesAsync = ref.watch(vaccinesProvider);
    final amendmentsAsync = ref.watch(amendmentsProvider(childId));

    return Scaffold(
      appBar: AppBar(title: const Text('Immunization Record')),
      body: ReadableWidth(
        child: childAsync.when(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorView(message: e.toString()),
          data: (child) {
            if (child == null) {
              return const EmptyState(message: 'Child not found');
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            child.fullName,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'Born ${DateFormat.yMMMd().format(child.dateOfBirth)} · ${child.ageLabel} · ${child.sex}',
                            style: TextStyle(
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    StatusChip(status: child.overallStatus),
                  ],
                ),
                const SizedBox(height: 12),
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: const Text(
                    'Child registration details',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text('Maintained by the BHW (view only)'),
                  children: [ChildRegistrationSummary(child: child)],
                ),
                const SizedBox(height: 4),
                PrimaryButton(
                  label: 'Record vaccination',
                  onPressed: () => context.push(
                    '/nurse/record-vaccination?childId=${child.id}',
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Bakuna · Doses · Petsa ng bakuna · Remarks',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  'Tap a dose to record it, set a return date, or correct an entry.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 10),
                switch ((schedulesAsync, vaccinesAsync)) {
                  (
                    AsyncData(value: final schedules),
                    AsyncData(value: final vaccines),
                  ) =>
                    ImmunizationRecordCard(
                      schedules: schedules,
                      vaccines: vaccines,
                      onDoseTap: (s) => _onDoseTap(context, ref, child, s),
                    ),
                  (AsyncError(:final error), _) ||
                  (
                    _,
                    AsyncError(:final error),
                  ) => ErrorView(message: error.toString()),
                  _ => const LoadingView(),
                },
                const SizedBox(height: 18),
                const Text(
                  'Correction history (audit trail)',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                amendmentsAsync.when(
                  loading: () => const LoadingView(),
                  error: (e, _) => ErrorView(message: e.toString()),
                  data: (list) => AmendmentHistoryList(amendments: list),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class NurseProfileScreen extends ConsumerWidget {
  const NurseProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).value;
    if (user == null) return const LoadingView();

    return ShellTabPage(
      header: const PageHeaderBar(title: 'Profile'),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          ProfileBanner(
            name: user.fullName,
            role: UserRole.nurse.label,
            roleIcon: Icons.medical_services_outlined,
            subtitle: user.barangayName ?? 'Barangay Puyat Health Station',
            infoItems: [
              ProfileInfoItem(
                label: 'Contact Number',
                value: user.contactNumber ?? 'No phone registered',
                icon: Icons.phone_outlined,
              ),
              ProfileInfoItem(
                label: 'Assigned Health Center',
                value: user.barangayName ?? 'Not assigned',
                icon: Icons.local_hospital_outlined,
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
                subtitle: 'Update full name and phone number',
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
    final child = await ref.read(dataRepositoryProvider).getChild(childId);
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
            .where(
              (s) =>
                  s.status == VaccineStatus.overdue ||
                  s.status == VaccineStatus.due,
            )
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Please select a child')));
      return;
    }
    if (_selectedScheduleIds.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Select a vaccine dose')));
      return;
    }
    if (_dateGiven == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select the date given')),
      );
      return;
    }

    final selectedSchedules =
        _pendingSchedules
            .where((s) => _selectedScheduleIds.contains(s.id))
            .toList()
          ..sort((a, b) => a.scheduledDate.compareTo(b.scheduledDate));

    // A child gets one dose of a vaccine series per visit, never two.
    final seriesSeen = <String>{};
    for (final s in selectedSchedules) {
      final series = (s.vaccineName ?? s.vaccineId)
          .replaceAll(RegExp(r'\s*\(Dose\s*\d+\)', caseSensitive: false), '')
          .trim();
      if (!seriesSeen.add(series)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Select only one $series dose per visit.'),
            backgroundColor: AppColors.error,
          ),
        );
        return;
      }
    }

    setState(() => _loading = true);
    final user = ref.read(authStateProvider).value!;
    final repo = ref.read(dataRepositoryProvider);
    final syncService = ref.read(syncServiceProvider);

    final saved = <ImmunizationSchedule>[];
    String? failure;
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

      try {
        await repo.recordVaccination(
          record: record,
          schedule: schedule,
          actor: user,
        );
      } catch (e) {
        failure = friendlyError(e);
        break;
      }
      saved.add(schedule);

      if (offline) {
        await syncService.saveRecordOffline(record);
      }
    }

    // Send a real-time push notification to the parent.
    if (_child!.parentId != null &&
        _child!.parentId!.isNotEmpty &&
        saved.isNotEmpty) {
      final vaccineNames = saved
          .map((s) => s.vaccineName ?? 'Vaccine')
          .join(', ');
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
    ref.invalidate(amendmentsProvider(_child!.id));
    ref.invalidate(childrenProvider);
    ref.invalidate(coverageStatsProvider);
    ref.invalidate(childProvider(_child!.id));
    ref.invalidate(defaultersProvider(null));
    if (user.barangayId != null) {
      ref.invalidate(defaultersProvider(user.barangayId));
    }

    if (failure != null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              saved.isEmpty
                  ? failure
                  : '${saved.length} dose(s) saved. Stopped: $failure',
            ),
            backgroundColor: AppColors.error,
          ),
        );
        setState(() => _loading = false);
        await _loadSchedules(_child!.id);
      }
      return;
    }

    if (mounted) {
      final count = saved.length;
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
            constraints: BoxConstraints(
              maxWidth: isDesktopLayout(context) ? double.infinity : 680,
            ),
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
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 20),
                            PrimaryButton(
                              label: 'Search & Select Child',
                              onPressed: () async {
                                final id = await context.push<String>(
                                  '/nurse/search?picker=true',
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
                              backgroundColor: AppColors.primary.withValues(
                                alpha: 0.12,
                              ),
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
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                  Text(
                                    '${_child!.purokName != null ? "${_child!.purokName}, " : ""}${_child!.barangayName ?? ""}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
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
                                    '/nurse/search?picker=true',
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
                            avatar: const Icon(
                              Icons.playlist_add_check,
                              size: 16,
                            ),
                            onPressed: () {
                              setState(() {
                                final dueOrOverdue = _pendingSchedules
                                    .where(
                                      (s) =>
                                          s.status == VaccineStatus.overdue ||
                                          s.status == VaccineStatus.due,
                                    )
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
                              Icon(
                                Icons.check_circle,
                                color: AppColors.success,
                              ),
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
                            final isSelected = _selectedScheduleIds.contains(
                              s.id,
                            );
                            return CheckboxListTile(
                              value: isSelected,
                              title: Text(
                                s.vaccineName ?? 'Vaccine Dose',
                                style: TextStyle(
                                  fontWeight: isSelected
                                      ? FontWeight.bold
                                      : FontWeight.w500,
                                ),
                              ),
                              subtitle: Text(
                                'Scheduled: ${DateFormat.yMMMd().format(s.scheduledDate)}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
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
                        final earliestAllowed =
                            _child?.dateOfBirth ?? DateTime(2015);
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
