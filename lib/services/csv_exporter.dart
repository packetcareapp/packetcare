import 'package:intl/intl.dart';

import '../config/constants.dart';
import '../models/models.dart';

class CsvExporter {
  static String exportImmunizationRecords(
    List<ImmunizationRecord> records,
    Map<String, String> childNames,
  ) {
    final buffer = StringBuffer();
    // CSV Header
    buffer.writeln(
      'Record ID,Child Name,Vaccine,Scheduled Date,Date Given,Status,Sync Status,Remarks',
    );

    final dateFormat = DateFormat('yyyy-MM-dd');
    for (final r in records) {
      final child = _escapeCsv(childNames[r.childId] ?? r.childId);
      final vaccine = _escapeCsv(r.vaccineName ?? r.vaccineId);
      final scheduled = r.scheduledDate != null
          ? dateFormat.format(r.scheduledDate!)
          : 'N/A';
      final given = r.dateGiven != null
          ? dateFormat.format(r.dateGiven!)
          : 'N/A';
      final status = r.status.label;
      final sync = r.syncStatus.name;
      final remarks = _escapeCsv(r.remarks ?? '');

      buffer.writeln(
        '${r.id},$child,$vaccine,$scheduled,$given,$status,$sync,$remarks',
      );
    }

    return buffer.toString();
  }

  static String exportBarangayCoverage(List<Barangay> barangays) {
    final buffer = StringBuffer();
    buffer.writeln(
      'Barangay ID,Barangay Name,Municipality,Target Coverage %,Current Coverage %',
    );

    for (final b in barangays) {
      final name = _escapeCsv(b.name);
      final mun = _escapeCsv(b.municipality);
      const target = '85';
      final current = b.coveragePercent?.toStringAsFixed(1) ?? '0.0';

      buffer.writeln('${b.id},$name,$mun,$target%,$current%');
    }

    return buffer.toString();
  }

  static String exportDefaulters(List<DefaulterEntry> defaulters) {
    final buffer = StringBuffer();
    buffer.writeln(
      'Child Name,Barangay,Contact Number,Missed Vaccine,Scheduled Date,Days Overdue',
    );

    final dateFormat = DateFormat('yyyy-MM-dd');
    for (final d in defaulters) {
      final child = _escapeCsv(d.child.fullName);
      final brgy = _escapeCsv(d.child.barangayName ?? '');
      final contact = _escapeCsv(d.child.contactNumber ?? '');
      final vaccine = _escapeCsv(d.missedSchedule.vaccineName ?? '');
      final scheduled = dateFormat.format(d.missedSchedule.scheduledDate);
      final overdue = d.daysOverdue;

      buffer.writeln('$child,$brgy,$contact,$vaccine,$scheduled,$overdue');
    }

    return buffer.toString();
  }

  static String _escapeCsv(String field) {
    if (field.contains(',') || field.contains('"') || field.contains('\n')) {
      return '"${field.replaceAll('"', '""')}"';
    }
    return field;
  }
}
