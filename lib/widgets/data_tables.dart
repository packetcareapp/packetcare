import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../config/app_theme.dart';
import '../config/constants.dart';
import '../models/models.dart';
import 'common_widgets.dart';

/// Desktop data tables (web system). Phones keep their card lists.

/// Card frame for a desktop table: scrolls vertically, and horizontally
/// when the window is narrower than the table.
class _TableFrame extends StatelessWidget {
  const _TableFrame({required this.table, required this.minWidth});

  final Widget table;
  final double minWidth;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.pageHorizontal,
        4,
        AppSpacing.pageHorizontal,
        24,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: LayoutBuilder(
            builder: (context, c) => SingleChildScrollView(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: c.maxWidth > minWidth ? c.maxWidth : minWidth,
                  ),
                  child: table,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

DataTableThemeData _tableTheme(BuildContext context) {
  final theme = Theme.of(context);
  return DataTableThemeData(
    headingTextStyle: theme.textTheme.labelLarge,
    dataTextStyle: theme.textTheme.bodyMedium,
    headingRowColor: WidgetStatePropertyAll(
      theme.colorScheme.surfaceContainerHigh,
    ),
    dividerThickness: 0.5,
    headingRowHeight: 44,
    dataRowMinHeight: 52,
    dataRowMaxHeight: 60,
    horizontalMargin: 16,
    columnSpacing: 24,
  );
}

int _statusRank(VaccineStatus s) => switch (s) {
  VaccineStatus.overdue => 0,
  VaccineStatus.due => 1,
  VaccineStatus.upcoming => 2,
  VaccineStatus.completed => 3,
};

/// Sortable table of child records. Tapping a row opens the record.
class ChildRecordsTable extends StatefulWidget {
  const ChildRecordsTable({
    super.key,
    required this.children,
    required this.onOpen,
  });

  final List<Child> children;
  final ValueChanged<Child> onOpen;

  @override
  State<ChildRecordsTable> createState() => _ChildRecordsTableState();
}

class _ChildRecordsTableState extends State<ChildRecordsTable> {
  int _sortColumn = 4; // status: most urgent first
  bool _ascending = true;

  List<Child> get _sorted {
    final list = [...widget.children];
    int cmp(Child a, Child b) => switch (_sortColumn) {
      0 => a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase()),
      1 => a.dateOfBirth.compareTo(b.dateOfBirth),
      3 => (a.purokName ?? '').compareTo(b.purokName ?? ''),
      _ => _statusRank(a.overallStatus).compareTo(_statusRank(b.overallStatus)),
    };
    list.sort((a, b) => _ascending ? cmp(a, b) : cmp(b, a));
    return list;
  }

  void _sort(int column, bool ascending) => setState(() {
    _sortColumn = column;
    _ascending = ascending;
  });

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return _TableFrame(
      minWidth: 880,
      table: DataTableTheme(
        data: _tableTheme(context),
        child: DataTable(
          key: const Key('child-records-table'),
          showCheckboxColumn: false,
          sortColumnIndex: _sortColumn,
          sortAscending: _ascending,
          columns: [
            DataColumn(label: const Text('Child'), onSort: _sort),
            DataColumn(label: const Text('Date of birth'), onSort: _sort),
            const DataColumn(label: Text('Sex')),
            DataColumn(label: const Text('Purok'), onSort: _sort),
            DataColumn(label: const Text('Status'), onSort: _sort),
            const DataColumn(label: Text('Mother / guardian')),
            const DataColumn(label: Text('Contact')),
          ],
          rows: [
            for (final c in _sorted)
              DataRow(
                onSelectChanged: (_) => widget.onOpen(c),
                cells: [
                  DataCell(
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.fullName,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          c.ageLabel,
                          style: TextStyle(fontSize: 12.5, color: muted),
                        ),
                      ],
                    ),
                  ),
                  DataCell(Text(DateFormat('MMM d, yyyy').format(c.dateOfBirth))),
                  DataCell(Text(c.sex)),
                  DataCell(Text(c.purokName ?? '—')),
                  DataCell(StatusChip(status: c.overallStatus, compact: true)),
                  DataCell(Text(c.motherName ?? c.guardianName ?? '—')),
                  DataCell(Text(c.contactNumber ?? '—')),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Sortable table of user accounts (admin).
class UserAccountsTable extends StatefulWidget {
  const UserAccountsTable({
    super.key,
    required this.users,
    required this.onOpen,
  });

  final List<AppUser> users;
  final ValueChanged<AppUser> onOpen;

  @override
  State<UserAccountsTable> createState() => _UserAccountsTableState();
}

class _UserAccountsTableState extends State<UserAccountsTable> {
  int _sortColumn = 0;
  bool _ascending = true;

  List<AppUser> get _sorted {
    final list = [...widget.users];
    int cmp(AppUser a, AppUser b) => switch (_sortColumn) {
      3 => (a.purokName ?? '').compareTo(b.purokName ?? ''),
      4 => a.status.index.compareTo(b.status.index),
      5 => a.createdAt.compareTo(b.createdAt),
      _ => a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase()),
    };
    list.sort((a, b) => _ascending ? cmp(a, b) : cmp(b, a));
    return list;
  }

  void _sort(int column, bool ascending) => setState(() {
    _sortColumn = column;
    _ascending = ascending;
  });

  @override
  Widget build(BuildContext context) {
    return _TableFrame(
      minWidth: 860,
      table: DataTableTheme(
        data: _tableTheme(context),
        child: DataTable(
          key: const Key('user-accounts-table'),
          showCheckboxColumn: false,
          sortColumnIndex: _sortColumn,
          sortAscending: _ascending,
          columns: [
            DataColumn(label: const Text('Name'), onSort: _sort),
            const DataColumn(label: Text('Email / username')),
            const DataColumn(label: Text('Contact')),
            DataColumn(label: const Text('Purok'), onSort: _sort),
            DataColumn(label: const Text('Status'), onSort: _sort),
            DataColumn(label: const Text('Created'), onSort: _sort),
          ],
          rows: [
            for (final u in _sorted)
              DataRow(
                onSelectChanged: (_) => widget.onOpen(u),
                cells: [
                  DataCell(
                    Row(
                      children: [
                        AvatarInitials(name: u.fullName, size: 32),
                        const SizedBox(width: 10),
                        Text(
                          u.fullName,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                  DataCell(Text(u.email ?? u.username ?? '—')),
                  DataCell(Text(u.contactNumber ?? '—')),
                  DataCell(Text(u.purokName ?? '—')),
                  DataCell(AccountStatusChip(status: u.status)),
                  DataCell(Text(DateFormat('MMM d, yyyy').format(u.createdAt))),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class AccountStatusChip extends StatelessWidget {
  const AccountStatusChip({super.key, required this.status});

  final AccountStatus status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      AccountStatus.active => AppColors.success,
      AccountStatus.pending => AppColors.warning,
      AccountStatus.disabled => AppColors.error,
    };
    final label = switch (status) {
      AccountStatus.active => 'Active',
      AccountStatus.pending => 'Pending approval',
      AccountStatus.disabled => 'Disabled',
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
