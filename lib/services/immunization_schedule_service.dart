import 'package:uuid/uuid.dart';

import '../config/constants.dart';
import '../models/models.dart';

class ImmunizationScheduleService {
  static const _uuid = Uuid();

  static List<ImmunizationSchedule> generateSchedules({
    required String childId,
    required DateTime dateOfBirth,
    required List<Vaccine> vaccines,
  }) {
    final now = DateTime.now();
    return vaccines.where((v) => v.isActive).map((vaccine) {
      final scheduledDate = dateOfBirth.add(Duration(days: vaccine.ageInDays));
      final status = computeStatus(scheduledDate, now);
      return ImmunizationSchedule(
        id: _uuid.v4(),
        childId: childId,
        vaccineId: vaccine.id,
        vaccineName: vaccine.displayName,
        scheduledDate: scheduledDate,
        status: status,
        recommendedAge: vaccine.recommendedAge,
      );
    }).toList();
  }

  static VaccineStatus computeStatus(
    DateTime scheduledDate,
    DateTime now, {
    bool completed = false,
  }) {
    if (completed) return VaccineStatus.completed;
    final today = DateTime(now.year, now.month, now.day);
    final scheduled = DateTime(
      scheduledDate.year,
      scheduledDate.month,
      scheduledDate.day,
    );
    final diff = today.difference(scheduled).inDays;

    if (diff > AppConstants.dueWindowDays) return VaccineStatus.overdue;
    if (diff >= 0) return VaccineStatus.due;
    if (diff >= -AppConstants.dueWindowDays) return VaccineStatus.upcoming;
    return VaccineStatus.upcoming;
  }

  /// Dynamically adjusts multi-dose schedules according to WHO/DOH minimum interval guidelines (28 days).
  /// If a preceding dose (e.g. Pentavalent 1) was given late, subsequent doses in that series
  /// are spaced at least [AppConstants.minDoseIntervalDays] days after the actual [dateGiven].
  static List<ImmunizationSchedule> recalculateSchedulesWithIntervals(
    List<ImmunizationSchedule> schedules, {
    DateTime? now,
  }) {
    final currentNow = now ?? DateTime.now();
    if (schedules.isEmpty) return schedules;

    final Map<String, List<ImmunizationSchedule>> seriesMap = {};
    for (final s in schedules) {
      final baseName = (s.vaccineName ?? '')
          .replaceAll(RegExp(r'\s*\(Dose\s*\d+\)', caseSensitive: false), '')
          .trim();
      seriesMap.putIfAbsent(baseName, () => []).add(s);
    }

    final Map<String, ImmunizationSchedule> updatedMap = {};

    for (final list in seriesMap.values) {
      list.sort((a, b) => a.scheduledDate.compareTo(b.scheduledDate));

      DateTime? lastDateGiven;
      for (int i = 0; i < list.length; i++) {
        var s = list[i];
        if (s.status == VaccineStatus.completed && s.dateGiven != null) {
          lastDateGiven = s.dateGiven;
          updatedMap[s.id] = s;
        } else {
          DateTime targetDate = s.scheduledDate;
          if (lastDateGiven != null) {
            final minAllowed = lastDateGiven.add(
              const Duration(days: AppConstants.minDoseIntervalDays),
            );
            if (minAllowed.isAfter(targetDate)) {
              targetDate = minAllowed;
            }
          }
          final newStatus = computeStatus(targetDate, currentNow);
          final updated = s.copyWith(
            scheduledDate: targetDate,
            status: newStatus,
          );
          updatedMap[s.id] = updated;
        }
      }
    }

    return schedules.map((s) => updatedMap[s.id] ?? s).toList();
  }

  static VaccineStatus computeChildOverallStatus(
    List<ImmunizationSchedule> schedules,
  ) {
    if (schedules.isEmpty) return VaccineStatus.upcoming;
    if (schedules.any((s) => s.status == VaccineStatus.overdue)) {
      return VaccineStatus.overdue;
    }
    if (schedules.any((s) => s.status == VaccineStatus.due)) {
      return VaccineStatus.due;
    }
    if (schedules.every((s) => s.status == VaccineStatus.completed)) {
      return VaccineStatus.completed;
    }
    return VaccineStatus.upcoming;
  }

  static double computeProgress(List<ImmunizationSchedule> schedules) {
    if (schedules.isEmpty) return 0;
    final completed = schedules
        .where((s) => s.status == VaccineStatus.completed)
        .length;
    return (completed / schedules.length) * 100;
  }

  static CoverageStats computeCoverageStats(
    List<ImmunizationSchedule> allSchedules,
    int childCount,
  ) {
    final completed = allSchedules
        .where((s) => s.status == VaccineStatus.completed)
        .length;
    final due = allSchedules.where((s) => s.status == VaccineStatus.due).length;
    final overdue = allSchedules
        .where((s) => s.status == VaccineStatus.overdue)
        .length;
    final upcoming = allSchedules
        .where((s) => s.status == VaccineStatus.upcoming)
        .length;
    final total = allSchedules.length;
    return CoverageStats(
      totalChildren: childCount,
      completed: completed,
      due: due,
      overdue: overdue,
      upcoming: upcoming,
      coveragePercent: total > 0 ? (completed / total) * 100 : 0,
    );
  }
}
