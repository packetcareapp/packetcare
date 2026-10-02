import '../../config/constants.dart';
import '../../data/locations/location_data.dart';
import '../../models/models.dart';
import '../../services/immunization_schedule_service.dart';

class MockData {
  static List<Barangay> get barangays => LocationData.barangays;
  static List<Purok> get puroks => LocationData.puroks;
  static List<Municipality> get municipalities => LocationData.municipalities;

  static final Map<String, List<ImmunizationSchedule>> childSchedules = {};
  static final List<ImmunizationRecord> records = [];

  static final vaccines = [
    const Vaccine(
      id: 'v1',
      vaccineName: 'BCG',
      recommendedAge: 'At birth',
      doseNumber: 1,
      ageInDays: 0,
    ),
    const Vaccine(
      id: 'v2',
      vaccineName: 'Hepatitis B',
      recommendedAge: 'At birth',
      doseNumber: 1,
      ageInDays: 0,
    ),
    const Vaccine(
      id: 'v3',
      vaccineName: 'Pentavalent',
      recommendedAge: '6 weeks',
      doseNumber: 1,
      ageInDays: 42,
    ),
    const Vaccine(
      id: 'v4',
      vaccineName: 'Pentavalent',
      recommendedAge: '10 weeks',
      doseNumber: 2,
      ageInDays: 70,
    ),
    const Vaccine(
      id: 'v5',
      vaccineName: 'Pentavalent',
      recommendedAge: '14 weeks',
      doseNumber: 3,
      ageInDays: 98,
    ),
    const Vaccine(
      id: 'v6',
      vaccineName: 'OPV',
      recommendedAge: '6 weeks',
      doseNumber: 1,
      ageInDays: 42,
    ),
    const Vaccine(
      id: 'v7',
      vaccineName: 'OPV',
      recommendedAge: '10 weeks',
      doseNumber: 2,
      ageInDays: 70,
    ),
    const Vaccine(
      id: 'v8',
      vaccineName: 'OPV',
      recommendedAge: '14 weeks',
      doseNumber: 3,
      ageInDays: 98,
    ),
    const Vaccine(
      id: 'v9',
      vaccineName: 'IPV',
      recommendedAge: '14 weeks',
      doseNumber: 1,
      ageInDays: 98,
    ),
    const Vaccine(
      id: 'v10',
      vaccineName: 'PCV',
      recommendedAge: '6 weeks',
      doseNumber: 1,
      ageInDays: 42,
    ),
    const Vaccine(
      id: 'v11',
      vaccineName: 'PCV',
      recommendedAge: '10 weeks',
      doseNumber: 2,
      ageInDays: 70,
    ),
    const Vaccine(
      id: 'v12',
      vaccineName: 'PCV',
      recommendedAge: '14 weeks',
      doseNumber: 3,
      ageInDays: 98,
    ),
    const Vaccine(
      id: 'v13',
      vaccineName: 'MMR',
      recommendedAge: '9 months',
      doseNumber: 1,
      ageInDays: 270,
    ),
  ];

  static final users = [
    AppUser(
      id: 'user-parent-1',
      fullName: 'Maria Santos',
      email: 'maria@email.com',
      username: 'maria_s',
      contactNumber: '09171234567',
      role: UserRole.parent,
      municipalityId: 'mun-carmen',
      barangayId: 'brgy-mun-carmen-puyat',
      purokId: 'purok-brgy-mun-carmen-puyat-1',
      municipalityName: 'Carmen',
      barangayName: 'Barangay Puyat',
      purokName: 'Purok 1',
      createdAt: DateTime(2024, 1, 15),
    ),
    AppUser(
      id: 'user-bhw-1',
      fullName: 'Ana Reyes',
      email: 'ana.bhw@email.com',
      username: 'ana_reyes',
      contactNumber: '09181234567',
      role: UserRole.bhw,
      municipalityId: 'mun-carmen',
      barangayId: 'brgy-mun-carmen-puyat',
      purokId: 'purok-brgy-mun-carmen-puyat-1',
      municipalityName: 'Carmen',
      barangayName: 'Barangay Puyat',
      purokName: 'Purok 1',
      createdAt: DateTime(2024, 1, 10),
    ),
    AppUser(
      id: 'user-admin-1',
      fullName: 'Dr. Juan Dela Cruz',
      email: 'admin@paketcare.gov',
      username: 'admin',
      contactNumber: '09191234567',
      role: UserRole.admin,
      municipalityName: 'Municipality of Carmen',
      createdAt: DateTime(2024, 1, 1),
    ),
  ];

  static final demoPassword = 'password123';

  static final children = [
    Child(
      id: 'child-1',
      parentId: 'user-parent-1',
      registeredBy: 'user-parent-1',
      fullName: 'Sofia Santos',
      dateOfBirth: DateTime(2024, 6, 15),
      sex: 'Female',
      birthplace: 'Carmen',
      barangayId: 'brgy-mun-carmen-puyat',
      purokId: 'purok-brgy-mun-carmen-puyat-1',
      barangayName: 'Barangay Puyat',
      purokName: 'Purok 1',
      guardianName: 'Maria Santos',
      contactNumber: '09171234567',
      overallStatus: VaccineStatus.due,
      createdAt: DateTime(2024, 6, 20),
    ),
    Child(
      id: 'child-2',
      parentId: 'user-parent-1',
      registeredBy: 'user-bhw-1',
      fullName: 'Miguel Santos',
      dateOfBirth: DateTime(2023, 3, 10),
      sex: 'Male',
      birthplace: 'Carmen',
      barangayId: 'brgy-mun-carmen-puyat',
      purokId: 'purok-brgy-mun-carmen-puyat-2',
      barangayName: 'Barangay Puyat',
      purokName: 'Purok 2',
      guardianName: 'Maria Santos',
      contactNumber: '09171234567',
      overallStatus: VaccineStatus.overdue,
      createdAt: DateTime(2023, 3, 15),
    ),
  ];

  static List<ImmunizationSchedule> schedulesForChild(String childId) {
    if (childSchedules.containsKey(childId)) {
      return childSchedules[childId]!;
    }
    final child = children.where((c) => c.id == childId).firstOrNull;
    if (child == null) return [];

    List<ImmunizationSchedule> list;
    if (childId == 'child-1' || childId == 'child-2') {
      list = vaccines.map((v) {
        final scheduled = child.dateOfBirth.add(Duration(days: v.ageInDays));
        final status = _computeStatus(scheduled, childId, v.id);
        return ImmunizationSchedule(
          id: 'sched-$childId-${v.id}',
          childId: childId,
          vaccineId: v.id,
          vaccineName: v.displayName,
          scheduledDate: scheduled,
          dateGiven: status == VaccineStatus.completed
              ? scheduled.add(const Duration(days: 1))
              : null,
          status: status,
          recommendedAge: v.recommendedAge,
        );
      }).toList();
    } else {
      list = ImmunizationScheduleService.generateSchedules(
        childId: childId,
        dateOfBirth: child.dateOfBirth,
        vaccines: vaccines,
      );
    }
    childSchedules[childId] = list;
    return list;
  }

  static VaccineStatus _computeStatus(
    DateTime scheduled,
    String childId,
    String vaccineId,
  ) {
    if (childId == 'child-1') {
      if (['v1', 'v2', 'v3', 'v6', 'v10'].contains(vaccineId)) {
        return VaccineStatus.completed;
      }
      if (['v4', 'v7', 'v11'].contains(vaccineId)) return VaccineStatus.due;
      return VaccineStatus.upcoming;
    }
    if (childId == 'child-2') {
      if (['v1', 'v2', 'v3', 'v4', 'v5', 'v6', 'v7', 'v8'].contains(vaccineId)) {
        return VaccineStatus.completed;
      }
      if (['v9', 'v12'].contains(vaccineId)) return VaccineStatus.overdue;
      return VaccineStatus.upcoming;
    }
    return VaccineStatus.upcoming;
  }

  static final notifications = [
    AppNotification(
      id: 'notif-1',
      userId: 'user-parent-1',
      childId: 'child-1',
      title: 'Vaccine Due Soon',
      message: 'Pentavalent (Dose 2) for Sofia Santos is due this week.',
      type: NotificationType.due,
      createdAt: DateTime.now().subtract(const Duration(hours: 2)),
    ),
    AppNotification(
      id: 'notif-2',
      userId: 'user-parent-1',
      childId: 'child-2',
      title: 'Overdue Vaccination',
      message: 'IPV for Miguel Santos is overdue. Please visit your BHW.',
      type: NotificationType.overdue,
      createdAt: DateTime.now().subtract(const Duration(days: 1)),
    ),
    AppNotification(
      id: 'notif-3',
      userId: 'user-parent-1',
      childId: 'child-1',
      title: 'Upcoming Reminder',
      message: 'PCV (Dose 2) scheduled next month for Sofia Santos.',
      type: NotificationType.reminder,
      isRead: true,
      createdAt: DateTime.now().subtract(const Duration(days: 3)),
    ),
  ];

  static CoverageStats get coverageStats => const CoverageStats(
    totalChildren: 892,
    completed: 4120,
    due: 156,
    overdue: 68,
    upcoming: 890,
    coveragePercent: 78.5,
  );
}
