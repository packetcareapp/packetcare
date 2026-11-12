import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../config/app_theme.dart';
import '../config/constants.dart';
import '../config/immunization_program.dart';
import '../models/models.dart';

Color immunizationStatusColor(VaccineStatus status) {
  switch (status) {
    case VaccineStatus.completed:
      return AppColors.success;
    case VaccineStatus.due:
      return AppColors.warning;
    case VaccineStatus.overdue:
      return AppColors.error;
    case VaccineStatus.upcoming:
      return AppColors.info;
  }
}

IconData immunizationStatusIcon(VaccineStatus status) {
  switch (status) {
    case VaccineStatus.completed:
      return Icons.check_rounded;
    case VaccineStatus.due:
      return Icons.schedule_rounded;
    case VaccineStatus.overdue:
      return Icons.priority_high_rounded;
    case VaccineStatus.upcoming:
      return Icons.event_outlined;
  }
}

/// One dose on the card, joined from the catalog and the child's schedule.
class ProgramDoseEntry {
  final ProgramDoseSlot slot;
  final ImmunizationSchedule schedule;

  const ProgramDoseEntry({required this.slot, required this.schedule});
}

/// Joins a child's schedules with the vaccine catalog and places every dose
/// on the configured program card.
Map<String, List<ProgramDoseEntry>> groupDosesByProgramVaccine({
  required List<ImmunizationSchedule> schedules,
  required List<Vaccine> vaccines,
  ImmunizationProgram program = ImmunizationProgram.current,
}) {
  final byId = {for (final v in vaccines) v.id: v};
  final result = <String, List<ProgramDoseEntry>>{};
  for (final s in schedules) {
    final vaccine = byId[s.vaccineId];
    if (vaccine == null) continue;
    final slot = program.slotFor(vaccine);
    if (slot == null) continue;
    result
        .putIfAbsent(slot.vaccine.code, () => [])
        .add(ProgramDoseEntry(slot: slot, schedule: s));
  }
  for (final list in result.values) {
    list.sort((a, b) => a.slot.doseNumber.compareTo(b.slot.doseNumber));
  }
  return result;
}

// =============================================================================
// PARENT VIEW — "Schedule ng pagbibigay ng bakuna" visit grid
// =============================================================================

/// Read-only parent view: vaccines as rows and visits (At Birth through the
/// 5th visit) as columns. Each cell shows the status and the actual or
/// expected date.
class ParentVisitScheduleGrid extends StatelessWidget {
  const ParentVisitScheduleGrid({
    super.key,
    required this.child,
    required this.schedules,
    required this.vaccines,
    this.program = ImmunizationProgram.current,
  });

  final Child child;
  final List<ImmunizationSchedule> schedules;
  final List<Vaccine> vaccines;
  final ImmunizationProgram program;

  static const double _vaccineColWidth = 156;
  static const double _visitColWidth = 88;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final grouped = groupDosesByProgramVaccine(
      schedules: schedules,
      vaccines: vaccines,
      program: program,
    );
    final border = theme.colorScheme.outlineVariant;
    final headerBg = AppColors.warning.withValues(alpha: 0.18);

    Widget headerCell(String title, String? sub, double width) => Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      decoration: BoxDecoration(
        color: headerBg,
        border: Border(right: BorderSide(color: border)),
      ),
      child: Column(
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
          ),
          if (sub != null) ...[
            const SizedBox(height: 2),
            Text(
              sub,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );

    final header = IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          headerCell('Bakuna', 'Sakit na maiiwasan', _vaccineColWidth),
          for (final visit in program.visits)
            headerCell(
              visit.label,
              '${visit.ageLabel}\n${DateFormat('MMM d, yy').format(child.dateOfBirth.add(Duration(days: visit.ageInDays)))}',
              _visitColWidth,
            ),
        ],
      ),
    );

    final rows = <Widget>[];
    for (final pv in program.vaccines) {
      final doses = grouped[pv.code] ?? const <ProgramDoseEntry>[];
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: _vaccineColWidth,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  border: Border(
                    right: BorderSide(color: border),
                    top: BorderSide(color: border),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      pv.cardName,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      pv.diseasesPrevented,
                      style: TextStyle(
                        fontSize: 11,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              for (final visit in program.visits)
                Container(
                  width: _visitColWidth,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    border: Border(
                      right: BorderSide(color: border),
                      top: BorderSide(color: border),
                    ),
                  ),
                  child: _GridDoseCell(
                    entry: doses
                        .where((d) => d.slot.visit.key == visit.key)
                        .firstOrNull,
                  ),
                ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(color: border),
              borderRadius: BorderRadius.circular(AppRadius.lg),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [header, ...rows],
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        const ImmunizationStatusLegend(),
      ],
    );
  }
}

class _GridDoseCell extends StatelessWidget {
  const _GridDoseCell({required this.entry});

  final ProgramDoseEntry? entry;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    if (e == null) return const SizedBox.shrink();
    final s = e.schedule;
    final color = immunizationStatusColor(s.status);
    final completed = s.status == VaccineStatus.completed;
    final date = completed ? (s.dateGiven ?? s.scheduledDate) : s.scheduledDate;
    return Tooltip(
      message:
          '${s.vaccineName ?? ''} · ${s.status.label}'
          '${s.remarks != null && s.remarks!.isNotEmpty ? '\n${s.remarks}' : ''}',
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: completed ? color : color.withValues(alpha: 0.12),
              shape: BoxShape.circle,
              border: Border.all(color: color, width: 1.5),
            ),
            child: Icon(
              immunizationStatusIcon(s.status),
              size: 16,
              color: completed ? Colors.white : color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            DateFormat('MM/dd/yy').format(date),
            style: TextStyle(
              fontSize: 11,
              fontWeight: completed ? FontWeight.w700 : FontWeight.w500,
              color: color,
            ),
          ),
          if (e.slot.vaccine.requiredDoses > 1)
            Text(
              'Dose ${e.slot.doseNumber}',
              style: TextStyle(
                fontSize: 11,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }
}

class ImmunizationStatusLegend extends StatelessWidget {
  const ImmunizationStatusLegend({super.key});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 14,
      runSpacing: 6,
      children: [
        for (final status in const [
          VaccineStatus.completed,
          VaccineStatus.due,
          VaccineStatus.overdue,
          VaccineStatus.upcoming,
        ])
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                immunizationStatusIcon(status),
                size: 14,
                color: immunizationStatusColor(status),
              ),
              const SizedBox(width: 4),
              Text(
                status.label,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
      ],
    );
  }
}

// =============================================================================
// BHW / NURSE VIEW — "Child Immunization Record" card
// =============================================================================

/// The immunization record in the layout of the DOH Child Immunization
/// Record card: Bakuna | Doses | Petsa ng bakuna (one slot per dose) |
/// Remarks. When [onDoseTap] is null the card is read-only (BHW, Admin).
class ImmunizationRecordCard extends StatelessWidget {
  const ImmunizationRecordCard({
    super.key,
    required this.schedules,
    required this.vaccines,
    this.onDoseTap,
    this.program = ImmunizationProgram.current,
  });

  final List<ImmunizationSchedule> schedules;
  final List<Vaccine> vaccines;
  final void Function(ImmunizationSchedule schedule)? onDoseTap;
  final ImmunizationProgram program;

  @override
  Widget build(BuildContext context) {
    final grouped = groupDosesByProgramVaccine(
      schedules: schedules,
      vaccines: vaccines,
      program: program,
    );
    return Column(
      children: [
        for (final pv in program.vaccines)
          _RecordVaccineRow(
            vaccine: pv,
            scheduleLabel: program.doseScheduleLabel(pv),
            doses: grouped[pv.code] ?? const [],
            onDoseTap: onDoseTap,
          ),
      ],
    );
  }
}

class _RecordVaccineRow extends StatelessWidget {
  const _RecordVaccineRow({
    required this.vaccine,
    required this.scheduleLabel,
    required this.doses,
    required this.onDoseTap,
  });

  final ProgramVaccine vaccine;
  final String scheduleLabel;
  final List<ProgramDoseEntry> doses;
  final void Function(ImmunizationSchedule schedule)? onDoseTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final remarks = doses
        .map((d) => d.schedule.remarks)
        .whereType<String>()
        .where((r) => r.trim().isNotEmpty)
        .toList();

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '${vaccine.requiredDoses}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFB45309),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      vaccine.cardName,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${vaccine.requiredDoses} dose${vaccine.requiredDoses > 1 ? 's' : ''} · $scheduleLabel',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (var i = 0; i < doses.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: _DoseSlot(entry: doses[i], onTap: onDoseTap),
                ),
              ],
            ],
          ),
          if (remarks.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Remarks: ${remarks.join(' · ')}',
              style: TextStyle(
                fontSize: 11.5,
                fontStyle: FontStyle.italic,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DoseSlot extends StatelessWidget {
  const _DoseSlot({required this.entry, required this.onTap});

  final ProgramDoseEntry entry;
  final void Function(ImmunizationSchedule schedule)? onTap;

  @override
  Widget build(BuildContext context) {
    final s = entry.schedule;
    final color = immunizationStatusColor(s.status);
    final completed = s.status == VaccineStatus.completed;
    final tap = onTap;
    return Material(
      color: color.withValues(alpha: completed ? 0.14 : 0.06),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: tap == null ? null : () => tap(s),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: color.withValues(alpha: 0.45)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    '${entry.slot.doseNumber}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    immunizationStatusIcon(s.status),
                    size: 14,
                    color: color,
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                completed && s.dateGiven != null
                    ? DateFormat('MM/dd/yy').format(s.dateGiven!)
                    : 'Due ${DateFormat('MM/dd/yy').format(s.scheduledDate)}',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: completed ? FontWeight.w700 : FontWeight.w500,
                  color: completed
                      ? null
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              Text(
                s.status.label,
                style: TextStyle(
                  fontSize: 11,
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

// =============================================================================
// CHILD REGISTRATION SUMMARY (BHW fields from the record header)
// =============================================================================

class ChildRegistrationSummary extends StatelessWidget {
  const ChildRegistrationSummary({super.key, required this.child});

  final Child child;

  static String _v(String? value) =>
      value == null || value.trim().isEmpty ? '—' : value;

  static String _num(double? value, String unit) =>
      value == null ? '—' : '${NumberFormat('0.##').format(value)} $unit';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final groups = <(String, List<(String, String)>)>[
      (
        'Child information',
        [
          ("Child's name", child.fullName),
          (
            'Date of birth',
            DateFormat('MMM d, yyyy').format(child.dateOfBirth),
          ),
          ('Place of birth', _v(child.birthplace)),
          ('Address', _v(child.address)),
        ],
      ),
      (
        'Parent / birth information',
        [
          ("Mother's name", _v(child.motherName)),
          ("Father's name", _v(child.fatherName)),
          ('Birth height', _num(child.birthHeightCm, 'cm')),
          ('Birth weight', _num(child.birthWeightKg, 'kg')),
          ('Sex', child.sex),
        ],
      ),
      (
        'Health center information',
        [
          ('Health center', _v(child.healthCenter)),
          ('Barangay', _v(child.barangayName)),
          ('Family no.', _v(child.familyNumber)),
        ],
      ),
    ];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var g = 0; g < groups.length; g++) ...[
            if (g > 0) const Divider(height: 20),
            Text(
              groups[g].$1.toUpperCase(),
              style: TextStyle(
                fontSize: 11,
                letterSpacing: 0.6,
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
            for (final (label, value) in groups[g].$2)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 110,
                      child: Text(
                        label,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        value,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

// =============================================================================
// AUDIT TRAIL
// =============================================================================

class AmendmentHistoryList extends StatelessWidget {
  const AmendmentHistoryList({super.key, required this.amendments});

  final List<VaccinationAmendment> amendments;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (amendments.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
          'No corrections have been made to this record.',
          style: TextStyle(
            fontSize: 12.5,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }
    final df = DateFormat('MMM d, yyyy');
    return Column(
      children: [
        for (final a in amendments)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              a.action == AmendmentAction.reversal
                  ? Icons.undo_rounded
                  : Icons.edit_calendar_outlined,
              color: a.action == AmendmentAction.reversal
                  ? AppColors.error
                  : AppColors.primary,
            ),
            title: Text(
              '${a.action == AmendmentAction.reversal ? 'Reversed' : 'Corrected'} · ${a.vaccineName ?? 'Vaccine'}',
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            subtitle: Text(
              [
                'Reason: ${a.reason}',
                if (a.action == AmendmentAction.correction)
                  'Date: ${a.previousDateGiven != null ? df.format(a.previousDateGiven!) : '—'} → ${a.newDateGiven != null ? df.format(a.newDateGiven!) : '—'}'
                else if (a.previousDateGiven != null)
                  'Was recorded as given ${df.format(a.previousDateGiven!)}',
                'By ${a.amendedByName ?? a.amendedBy} · ${DateFormat('MMM d, yyyy h:mm a').format(a.amendedAt)}',
              ].join('\n'),
              style: const TextStyle(fontSize: 12),
            ),
            isThreeLine: true,
          ),
      ],
    );
  }
}
