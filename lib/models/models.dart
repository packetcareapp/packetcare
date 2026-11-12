import '../config/constants.dart';

class AppUser {
  final String id;
  final String fullName;
  final String? email;
  final String? username;
  final String? contactNumber;
  final UserRole role;
  final String? barangayId;
  final String? purokId;
  final String? municipalityId;
  final String? barangayName;
  final String? purokName;
  final String? municipalityName;
  final AccountStatus status;
  final DateTime createdAt;

  const AppUser({
    required this.id,
    required this.fullName,
    this.email,
    this.username,
    this.contactNumber,
    required this.role,
    this.barangayId,
    this.purokId,
    this.municipalityId,
    this.barangayName,
    this.purokName,
    this.municipalityName,
    this.status = AccountStatus.active,
    required this.createdAt,
  });

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      id: json['id'] as String,
      fullName: json['full_name'] as String? ?? json['fullName'] as String,
      email: json['email'] as String?,
      username: json['username'] as String?,
      contactNumber:
          json['contact_number'] as String? ?? json['contactNumber'] as String?,
      role: UserRoleExt.fromString(json['role'] as String? ?? 'parent'),
      barangayId:
          json['barangay_id'] as String? ?? json['barangayId'] as String?,
      purokId: json['purok_id'] as String? ?? json['purokId'] as String?,
      municipalityId:
          json['municipality_id'] as String? ??
          json['municipalityId'] as String?,
      barangayName:
          json['barangay_name'] as String? ?? json['barangayName'] as String?,
      purokName: json['purok_name'] as String? ?? json['purokName'] as String?,
      municipalityName:
          json['municipality_name'] as String? ??
          json['municipalityName'] as String?,
      status: _parseStatus(json['status'] as String?),
      createdAt:
          DateTime.tryParse(json['created_at']?.toString() ?? '') ??
          DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'full_name': fullName,
    'email': email,
    'username': username,
    'contact_number': contactNumber,
    'role': role.value,
    'barangay_id': barangayId,
    'purok_id': purokId,
    'municipality_id': municipalityId,
    'barangay_name': barangayName,
    'purok_name': purokName,
    'municipality_name': municipalityName,
    'status': status.name,
    'created_at': createdAt.toIso8601String(),
  };

  AppUser copyWith({
    String? fullName,
    String? email,
    String? username,
    String? contactNumber,
    String? barangayId,
    String? purokId,
    String? municipalityId,
    String? barangayName,
    String? purokName,
    String? municipalityName,
    AccountStatus? status,
  }) {
    return AppUser(
      id: id,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      username: username ?? this.username,
      contactNumber: contactNumber ?? this.contactNumber,
      role: role,
      barangayId: barangayId ?? this.barangayId,
      purokId: purokId ?? this.purokId,
      municipalityId: municipalityId ?? this.municipalityId,
      barangayName: barangayName ?? this.barangayName,
      purokName: purokName ?? this.purokName,
      municipalityName: municipalityName ?? this.municipalityName,
      status: status ?? this.status,
      createdAt: createdAt,
    );
  }

  static AccountStatus _parseStatus(String? value) {
    switch (value?.toLowerCase()) {
      case 'disabled':
        return AccountStatus.disabled;
      case 'pending':
        return AccountStatus.pending;
      default:
        return AccountStatus.active;
    }
  }
}

class Child {
  final String id;
  final String? parentId;
  final String? registeredBy;
  final String fullName;
  final DateTime dateOfBirth;
  final String sex;
  final String? birthplace;
  final String? barangayId;
  final String? purokId;
  final String? barangayName;
  final String? purokName;
  final String? birthHistory;
  final String? guardianName;
  final String? contactNumber;
  final String? address;
  final String? motherName;
  final String? fatherName;
  final double? birthHeightCm;
  final double? birthWeightKg;
  final String? healthCenter;
  final String? familyNumber;
  final VaccineStatus overallStatus;
  final DateTime createdAt;

  const Child({
    required this.id,
    this.parentId,
    this.registeredBy,
    required this.fullName,
    required this.dateOfBirth,
    required this.sex,
    this.birthplace,
    this.barangayId,
    this.purokId,
    this.barangayName,
    this.purokName,
    this.birthHistory,
    this.guardianName,
    this.contactNumber,
    this.address,
    this.motherName,
    this.fatherName,
    this.birthHeightCm,
    this.birthWeightKg,
    this.healthCenter,
    this.familyNumber,
    this.overallStatus = VaccineStatus.upcoming,
    required this.createdAt,
  });

  static double? _parseDouble(dynamic v) {
    if (v == null) return null;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString());
  }

  int get ageInMonths {
    final now = DateTime.now();
    var months =
        (now.year - dateOfBirth.year) * 12 + now.month - dateOfBirth.month;
    if (now.day < dateOfBirth.day) {
      months--;
    }
    return months < 0 ? 0 : months;
  }

  String get ageLabel {
    final months = ageInMonths;
    if (months < 1) {
      final days = DateTime.now().difference(dateOfBirth).inDays;
      if (days <= 0) return 'Newborn';
      return '$days days';
    }
    if (months < 12) return '$months mo';
    final years = months ~/ 12;
    final rem = months % 12;
    return rem > 0 ? '$years yr $rem mo' : '$years yr';
  }

  factory Child.fromJson(Map<String, dynamic> json) {
    return Child(
      id: json['id'] as String,
      parentId: json['parent_id'] as String? ?? json['parentId'] as String?,
      registeredBy:
          json['registered_by'] as String? ?? json['registeredBy'] as String?,
      fullName: json['full_name'] as String? ?? json['fullName'] as String,
      dateOfBirth: DateTime.parse(
        json['date_of_birth'] as String? ?? json['dateOfBirth'] as String,
      ),
      sex: json['sex'] as String,
      birthplace: json['birthplace'] as String?,
      barangayId:
          json['barangay_id'] as String? ?? json['barangayId'] as String?,
      purokId: json['purok_id'] as String? ?? json['purokId'] as String?,
      barangayName:
          json['barangay_name'] as String? ?? json['barangayName'] as String?,
      purokName: json['purok_name'] as String? ?? json['purokName'] as String?,
      birthHistory:
          json['birth_history'] as String? ?? json['birthHistory'] as String?,
      guardianName:
          json['guardian_name'] as String? ?? json['guardianName'] as String?,
      contactNumber:
          json['contact_number'] as String? ?? json['contactNumber'] as String?,
      address: json['address'] as String?,
      motherName:
          json['mother_name'] as String? ?? json['motherName'] as String?,
      fatherName:
          json['father_name'] as String? ?? json['fatherName'] as String?,
      birthHeightCm: _parseDouble(
        json['birth_height_cm'] ?? json['birthHeightCm'],
      ),
      birthWeightKg: _parseDouble(
        json['birth_weight_kg'] ?? json['birthWeightKg'],
      ),
      healthCenter:
          json['health_center'] as String? ?? json['healthCenter'] as String?,
      familyNumber:
          json['family_number'] as String? ?? json['familyNumber'] as String?,
      overallStatus: VaccineStatusExt.fromString(
        json['overall_status'] as String? ?? 'upcoming',
      ),
      createdAt:
          DateTime.tryParse(json['created_at']?.toString() ?? '') ??
          DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'parent_id': parentId,
    'registered_by': registeredBy,
    'full_name': fullName,
    'date_of_birth': dateOfBirth.toIso8601String().split('T').first,
    'sex': sex,
    'birthplace': birthplace,
    'barangay_id': barangayId,
    'purok_id': purokId,
    'barangay_name': barangayName,
    'purok_name': purokName,
    'birth_history': birthHistory,
    'guardian_name': guardianName,
    'contact_number': contactNumber,
    'address': address,
    'mother_name': motherName,
    'father_name': fatherName,
    'birth_height_cm': birthHeightCm,
    'birth_weight_kg': birthWeightKg,
    'health_center': healthCenter,
    'family_number': familyNumber,
    'overall_status': overallStatus.value,
    'created_at': createdAt.toIso8601String(),
  };

  /// Columns of the `children` table only. Display fields (barangay/purok
  /// names, overall status) are derived and not stored.
  Map<String, dynamic> toDbJson() => toJson()
    ..remove('barangay_name')
    ..remove('purok_name')
    ..remove('overall_status');

  Child copyWith({
    String? parentId,
    String? fullName,
    DateTime? dateOfBirth,
    String? sex,
    String? birthplace,
    String? barangayId,
    String? purokId,
    String? barangayName,
    String? purokName,
    String? birthHistory,
    String? guardianName,
    String? contactNumber,
    String? address,
    String? motherName,
    String? fatherName,
    double? birthHeightCm,
    double? birthWeightKg,
    String? healthCenter,
    String? familyNumber,
    VaccineStatus? overallStatus,
  }) => Child(
    id: id,
    parentId: parentId ?? this.parentId,
    registeredBy: registeredBy,
    fullName: fullName ?? this.fullName,
    dateOfBirth: dateOfBirth ?? this.dateOfBirth,
    sex: sex ?? this.sex,
    birthplace: birthplace ?? this.birthplace,
    barangayId: barangayId ?? this.barangayId,
    purokId: purokId ?? this.purokId,
    barangayName: barangayName ?? this.barangayName,
    purokName: purokName ?? this.purokName,
    birthHistory: birthHistory ?? this.birthHistory,
    guardianName: guardianName ?? this.guardianName,
    contactNumber: contactNumber ?? this.contactNumber,
    address: address ?? this.address,
    motherName: motherName ?? this.motherName,
    fatherName: fatherName ?? this.fatherName,
    birthHeightCm: birthHeightCm ?? this.birthHeightCm,
    birthWeightKg: birthWeightKg ?? this.birthWeightKg,
    healthCenter: healthCenter ?? this.healthCenter,
    familyNumber: familyNumber ?? this.familyNumber,
    overallStatus: overallStatus ?? this.overallStatus,
    createdAt: createdAt,
  );
}

class Vaccine {
  final String id;
  final String vaccineName;
  final String? description;
  final String recommendedAge;
  final int doseNumber;
  final int ageInDays;
  final bool isActive;

  const Vaccine({
    required this.id,
    required this.vaccineName,
    this.description,
    required this.recommendedAge,
    required this.doseNumber,
    required this.ageInDays,
    this.isActive = true,
  });

  String get displayName =>
      doseNumber > 1 ? '$vaccineName (Dose $doseNumber)' : vaccineName;

  factory Vaccine.fromJson(Map<String, dynamic> json) => Vaccine(
    id: json['id'] as String,
    vaccineName:
        json['vaccine_name'] as String? ?? json['vaccineName'] as String,
    description: json['description'] as String?,
    recommendedAge:
        json['recommended_age'] as String? ?? json['recommendedAge'] as String,
    doseNumber: json['dose_number'] as int? ?? json['doseNumber'] as int? ?? 1,
    ageInDays: json['age_in_days'] as int? ?? json['ageInDays'] as int? ?? 0,
    isActive: json['is_active'] as bool? ?? json['isActive'] as bool? ?? true,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'vaccine_name': vaccineName,
    'description': description,
    'recommended_age': recommendedAge,
    'dose_number': doseNumber,
    'age_in_days': ageInDays,
    'is_active': isActive,
  };
}

class ImmunizationSchedule {
  final String id;
  final String childId;
  final String vaccineId;
  final String? vaccineName;
  final DateTime scheduledDate;
  final DateTime? dateGiven;
  final VaccineStatus status;
  final String? recommendedAge;
  final String? remarks;

  const ImmunizationSchedule({
    required this.id,
    required this.childId,
    required this.vaccineId,
    this.vaccineName,
    required this.scheduledDate,
    this.dateGiven,
    required this.status,
    this.recommendedAge,
    this.remarks,
  });

  factory ImmunizationSchedule.fromJson(Map<String, dynamic> json) =>
      ImmunizationSchedule(
        id: json['id'] as String,
        childId: json['child_id'] as String? ?? json['childId'] as String,
        vaccineId: json['vaccine_id'] as String? ?? json['vaccineId'] as String,
        vaccineName:
            json['vaccine_name'] as String? ?? json['vaccineName'] as String?,
        scheduledDate: DateTime.parse(
          json['scheduled_date'] as String? ?? json['scheduledDate'] as String,
        ),
        dateGiven: json['date_given'] != null
            ? DateTime.parse(json['date_given'] as String)
            : json['dateGiven'] != null
            ? DateTime.parse(json['dateGiven'] as String)
            : null,
        status: VaccineStatusExt.fromString(
          json['status'] as String? ?? 'upcoming',
        ),
        recommendedAge:
            json['recommended_age'] as String? ??
            json['recommendedAge'] as String?,
        remarks: json['remarks'] as String?,
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'child_id': childId,
    'vaccine_id': vaccineId,
    'vaccine_name': vaccineName,
    'scheduled_date': scheduledDate.toIso8601String().split('T').first,
    'date_given': dateGiven?.toIso8601String().split('T').first,
    'status': status.value,
    'recommended_age': recommendedAge,
    'remarks': remarks,
  };

  /// Columns of the `immunization_schedules` table only (vaccine name and
  /// age label come from the joined `vaccines` row).
  Map<String, dynamic> toDbJson() => toJson()
    ..remove('vaccine_name')
    ..remove('recommended_age');

  ImmunizationSchedule copyWith({
    VaccineStatus? status,
    DateTime? scheduledDate,
    DateTime? dateGiven,
    bool clearDateGiven = false,
    String? remarks,
  }) => ImmunizationSchedule(
    id: id,
    childId: childId,
    vaccineId: vaccineId,
    vaccineName: vaccineName,
    scheduledDate: scheduledDate ?? this.scheduledDate,
    dateGiven: clearDateGiven ? null : (dateGiven ?? this.dateGiven),
    status: status ?? this.status,
    recommendedAge: recommendedAge,
    remarks: remarks ?? this.remarks,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ImmunizationSchedule &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;
}

class ImmunizationRecord {
  final String id;
  final String childId;
  final String vaccineId;
  final String? vaccineName;
  final DateTime? scheduledDate;
  final DateTime? dateGiven;
  final String? recordedBy;
  final String? verifiedBy;
  final VaccineStatus status;
  final String? remarks;
  final SyncStatus syncStatus;
  final DateTime createdAt;

  /// Set when a correction voids the entry. Clinical entries are never
  /// deleted: a voided entry stays in history but no longer counts as an
  /// administered dose.
  final DateTime? voidedAt;
  final String? voidReason;

  bool get isVoided => voidedAt != null;

  const ImmunizationRecord({
    required this.id,
    required this.childId,
    required this.vaccineId,
    this.vaccineName,
    this.scheduledDate,
    this.dateGiven,
    this.recordedBy,
    this.verifiedBy,
    required this.status,
    this.remarks,
    this.syncStatus = SyncStatus.synced,
    required this.createdAt,
    this.voidedAt,
    this.voidReason,
  });

  factory ImmunizationRecord.fromJson(
    Map<String, dynamic> json,
  ) => ImmunizationRecord(
    id: json['id'] as String,
    childId: json['child_id'] as String? ?? json['childId'] as String,
    vaccineId: json['vaccine_id'] as String? ?? json['vaccineId'] as String,
    vaccineName:
        json['vaccine_name'] as String? ?? json['vaccineName'] as String?,
    scheduledDate: json['scheduled_date'] != null
        ? DateTime.parse(json['scheduled_date'] as String)
        : null,
    dateGiven: json['date_given'] != null
        ? DateTime.parse(json['date_given'] as String)
        : null,
    recordedBy: json['recorded_by'] as String? ?? json['recordedBy'] as String?,
    verifiedBy: json['verified_by'] as String? ?? json['verifiedBy'] as String?,
    status: VaccineStatusExt.fromString(
      json['status'] as String? ?? 'upcoming',
    ),
    remarks: json['remarks'] as String?,
    syncStatus: _parseSync(json['sync_status'] as String?),
    createdAt:
        DateTime.tryParse(json['created_at']?.toString() ?? '') ??
        DateTime.now(),
    voidedAt: DateTime.tryParse(json['voided_at']?.toString() ?? ''),
    voidReason: json['void_reason'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'child_id': childId,
    'vaccine_id': vaccineId,
    'vaccine_name': vaccineName,
    'scheduled_date': scheduledDate?.toIso8601String().split('T').first,
    'date_given': dateGiven?.toIso8601String().split('T').first,
    'recorded_by': recordedBy,
    'verified_by': verifiedBy,
    'status': status.value,
    'remarks': remarks,
    'sync_status': syncStatus.name,
    'created_at': createdAt.toIso8601String(),
    'voided_at': voidedAt?.toIso8601String(),
    'void_reason': voidReason,
  };

  /// Columns of the `immunization_records` table only. The local-only
  /// 'offline' sync state is stored as 'pending'.
  Map<String, dynamic> toDbJson() => toJson()
    ..remove('vaccine_name')
    ..['sync_status'] = syncStatus == SyncStatus.offline
        ? SyncStatus.pending.name
        : syncStatus.name;

  ImmunizationRecord copyWith({
    String? id,
    String? childId,
    String? vaccineId,
    String? vaccineName,
    DateTime? scheduledDate,
    DateTime? dateGiven,
    String? recordedBy,
    String? verifiedBy,
    VaccineStatus? status,
    String? remarks,
    SyncStatus? syncStatus,
    DateTime? createdAt,
    DateTime? voidedAt,
    String? voidReason,
  }) => ImmunizationRecord(
    id: id ?? this.id,
    childId: childId ?? this.childId,
    vaccineId: vaccineId ?? this.vaccineId,
    vaccineName: vaccineName ?? this.vaccineName,
    scheduledDate: scheduledDate ?? this.scheduledDate,
    dateGiven: dateGiven ?? this.dateGiven,
    recordedBy: recordedBy ?? this.recordedBy,
    verifiedBy: verifiedBy ?? this.verifiedBy,
    status: status ?? this.status,
    remarks: remarks ?? this.remarks,
    syncStatus: syncStatus ?? this.syncStatus,
    createdAt: createdAt ?? this.createdAt,
    voidedAt: voidedAt ?? this.voidedAt,
    voidReason: voidReason ?? this.voidReason,
  );

  static SyncStatus _parseSync(String? value) {
    switch (value?.toLowerCase()) {
      case 'pending':
        return SyncStatus.pending;
      case 'failed':
        return SyncStatus.failed;
      case 'offline':
        return SyncStatus.offline;
      default:
        return SyncStatus.synced;
    }
  }
}

enum AmendmentAction { correction, reversal }

/// Audit-trail entry for a change to a recorded vaccination: who made it,
/// when, why, and the values before and after.
class VaccinationAmendment {
  final String id;
  final String childId;
  final String scheduleId;
  final String vaccineId;
  final String? vaccineName;
  final AmendmentAction action;
  final DateTime? previousDateGiven;
  final DateTime? newDateGiven;
  final String? previousRemarks;
  final String? newRemarks;
  final String reason;
  final String amendedBy;
  final String? amendedByName;
  final DateTime amendedAt;

  const VaccinationAmendment({
    required this.id,
    required this.childId,
    required this.scheduleId,
    required this.vaccineId,
    this.vaccineName,
    required this.action,
    this.previousDateGiven,
    this.newDateGiven,
    this.previousRemarks,
    this.newRemarks,
    required this.reason,
    required this.amendedBy,
    this.amendedByName,
    required this.amendedAt,
  });

  static DateTime? _date(dynamic v) =>
      v == null ? null : DateTime.tryParse(v.toString());

  factory VaccinationAmendment.fromJson(Map<String, dynamic> json) =>
      VaccinationAmendment(
        id: json['id'] as String,
        childId: json['child_id'] as String,
        scheduleId: json['schedule_id'] as String,
        vaccineId: json['vaccine_id'] as String,
        vaccineName: json['vaccine_name'] as String?,
        action: (json['action'] as String?) == 'reversal'
            ? AmendmentAction.reversal
            : AmendmentAction.correction,
        previousDateGiven: _date(json['previous_date_given']),
        newDateGiven: _date(json['new_date_given']),
        previousRemarks: json['previous_remarks'] as String?,
        newRemarks: json['new_remarks'] as String?,
        reason: json['reason'] as String? ?? '',
        amendedBy: json['amended_by'] as String,
        amendedByName: json['amended_by_name'] as String?,
        amendedAt: _date(json['amended_at']) ?? DateTime.now(),
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'child_id': childId,
    'schedule_id': scheduleId,
    'vaccine_id': vaccineId,
    'vaccine_name': vaccineName,
    'action': action.name,
    'previous_date_given': previousDateGiven
        ?.toIso8601String()
        .split('T')
        .first,
    'new_date_given': newDateGiven?.toIso8601String().split('T').first,
    'previous_remarks': previousRemarks,
    'new_remarks': newRemarks,
    'reason': reason,
    'amended_by': amendedBy,
    'amended_by_name': amendedByName,
    'amended_at': amendedAt.toIso8601String(),
  };
}

class AppNotification {
  final String id;
  final String userId;
  final String? childId;
  final String title;
  final String message;
  final NotificationType type;
  final bool isRead;
  final DateTime? sentAt;
  final DateTime createdAt;

  const AppNotification({
    required this.id,
    required this.userId,
    this.childId,
    required this.title,
    required this.message,
    required this.type,
    this.isRead = false,
    this.sentAt,
    required this.createdAt,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) =>
      AppNotification(
        id: json['id'] as String,
        userId: json['user_id'] as String? ?? json['userId'] as String,
        childId: json['child_id'] as String? ?? json['childId'] as String?,
        title: json['title'] as String,
        message: json['message'] as String,
        type: _parseType(
          json['notification_type'] as String? ?? json['type'] as String?,
        ),
        isRead:
            (json['status'] as String? ?? '') == 'read' ||
            json['isRead'] == true,
        sentAt: json['sent_at'] != null
            ? DateTime.parse(json['sent_at'] as String)
            : null,
        createdAt:
            DateTime.tryParse(json['created_at']?.toString() ?? '') ??
            DateTime.now(),
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'user_id': userId,
    if (childId != null) 'child_id': childId,
    'title': title,
    'message': message,
    'notification_type': type.name,
    'status': isRead ? 'read' : 'unread',
    if (sentAt != null) 'sent_at': sentAt!.toIso8601String(),
    'created_at': createdAt.toIso8601String(),
  };

  AppNotification copyWith({
    String? id,
    String? userId,
    String? childId,
    String? title,
    String? message,
    NotificationType? type,
    bool? isRead,
    DateTime? sentAt,
    DateTime? createdAt,
  }) => AppNotification(
    id: id ?? this.id,
    userId: userId ?? this.userId,
    childId: childId ?? this.childId,
    title: title ?? this.title,
    message: message ?? this.message,
    type: type ?? this.type,
    isRead: isRead ?? this.isRead,
    sentAt: sentAt ?? this.sentAt,
    createdAt: createdAt ?? this.createdAt,
  );

  static NotificationType _parseType(String? value) {
    switch (value?.toLowerCase()) {
      case 'due':
        return NotificationType.due;
      case 'overdue':
        return NotificationType.overdue;
      case 'update':
        return NotificationType.update;
      case 'system':
        return NotificationType.system;
      default:
        return NotificationType.reminder;
    }
  }
}

class Barangay {
  final String id;
  final String name;
  final String municipality;
  final String? municipalityId;
  final int? childCount;
  final double? coveragePercent;
  final String? assignedBhw;

  const Barangay({
    required this.id,
    required this.name,
    required this.municipality,
    this.municipalityId,
    this.childCount,
    this.coveragePercent,
    this.assignedBhw,
  });

  factory Barangay.fromJson(Map<String, dynamic> json) => Barangay(
    id: json['id'] as String,
    name: json['name'] as String,
    municipality: json['municipality'] as String,
    municipalityId:
        json['municipality_id'] as String? ?? json['municipalityId'] as String?,
    childCount: json['child_count'] as int? ?? json['childCount'] as int?,
    coveragePercent:
        (json['coverage_percent'] as num?)?.toDouble() ??
        (json['coveragePercent'] as num?)?.toDouble(),
    assignedBhw:
        json['assigned_bhw'] as String? ?? json['assignedBhw'] as String?,
  );
}

class Municipality {
  final String id;
  final String name;
  final String province;
  final bool isPrimary;
  final int targetCoverage;
  final double currentCoverage;

  const Municipality({
    required this.id,
    required this.name,
    required this.province,
    this.isPrimary = false,
    required this.targetCoverage,
    required this.currentCoverage,
  });
}

class MunicipalCoverage {
  final Municipality municipality;
  final int totalChildren;
  final int totalBarangays;
  final double coveragePercent;
  final int due;
  final int overdue;
  final List<Barangay> barangays;

  const MunicipalCoverage({
    required this.municipality,
    required this.totalChildren,
    required this.totalBarangays,
    required this.coveragePercent,
    required this.due,
    required this.overdue,
    required this.barangays,
  });
}

class RoadmapMilestone {
  final String period;
  final double targetPercent;
  final double currentPercent;
  final String status;

  const RoadmapMilestone({
    required this.period,
    required this.targetPercent,
    required this.currentPercent,
    required this.status,
  });

  String get statusLabel {
    switch (status) {
      case 'on_track':
        return 'On Track';
      case 'at_risk':
        return 'At Risk';
      default:
        return 'Behind';
    }
  }
}

class Purok {
  final String id;
  final String barangayId;
  final String name;

  const Purok({required this.id, required this.barangayId, required this.name});

  factory Purok.fromJson(Map<String, dynamic> json) => Purok(
    id: json['id'] as String,
    barangayId: json['barangay_id'] as String? ?? json['barangayId'] as String,
    name: json['name'] as String,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'barangay_id': barangayId,
    'name': name,
  };

  Purok copyWith({String? id, String? barangayId, String? name}) => Purok(
    id: id ?? this.id,
    barangayId: barangayId ?? this.barangayId,
    name: name ?? this.name,
  );
}

class DefaulterEntry {
  final Child child;
  final ImmunizationSchedule missedSchedule;
  final int daysOverdue;
  final String? assignedBhw;
  final bool followUpDone;

  const DefaulterEntry({
    required this.child,
    required this.missedSchedule,
    required this.daysOverdue,
    this.assignedBhw,
    this.followUpDone = false,
  });
}

class CoverageStats {
  final int totalChildren;
  final int completed;
  final int due;
  final int overdue;
  final int upcoming;
  final double coveragePercent;

  const CoverageStats({
    required this.totalChildren,
    required this.completed,
    required this.due,
    required this.overdue,
    required this.upcoming,
    required this.coveragePercent,
  });
}

enum ServiceRequestType {
  vaccineCertificate('Immunization Certificate'),
  clinicAppointment('Clinic Visit Appointment'),
  homeVisit('BHW Home Visit Request'),
  recordCorrection('Record Correction / Update'),
  generalInquiry('Health Consultation'),
  supplyMedicine('Medicine & Vitamin Supply');

  final String label;
  const ServiceRequestType(this.label);

  static ServiceRequestType fromString(String? val) {
    return ServiceRequestType.values.firstWhere(
      (e) =>
          e.name.toLowerCase() == (val ?? '').toLowerCase() ||
          e.label.toLowerCase() == (val ?? '').toLowerCase(),
      orElse: () => ServiceRequestType.clinicAppointment,
    );
  }
}

enum RequestStatus {
  submitted('Submitted'),
  processing('Processing'),
  ready('Ready for Pickup'),
  completed('Completed'),
  rejected('Rejected');

  final String label;
  const RequestStatus(this.label);

  static RequestStatus fromString(String? val) {
    return RequestStatus.values.firstWhere(
      (e) =>
          e.name.toLowerCase() == (val ?? '').toLowerCase() ||
          e.label.toLowerCase() == (val ?? '').toLowerCase(),
      orElse: () => RequestStatus.submitted,
    );
  }
}

class ServiceRequest {
  final String id;
  final String referenceNumber;
  final String residentId;
  final String residentName;
  final String? contactNumber;
  final String? purokName;
  final String? childId;
  final String? childName;
  final ServiceRequestType type;
  final String notes;
  final RequestStatus status;
  final String? staffNotes;
  final String? rejectionReason;
  final String? assignedStaffName;
  final DateTime submissionDate;
  final DateTime lastUpdate;

  const ServiceRequest({
    required this.id,
    required this.referenceNumber,
    required this.residentId,
    required this.residentName,
    this.contactNumber,
    this.purokName,
    this.childId,
    this.childName,
    required this.type,
    required this.notes,
    this.status = RequestStatus.submitted,
    this.staffNotes,
    this.rejectionReason,
    this.assignedStaffName,
    required this.submissionDate,
    required this.lastUpdate,
  });

  factory ServiceRequest.fromJson(Map<String, dynamic> json) => ServiceRequest(
    id: json['id'] as String,
    referenceNumber:
        json['reference_number'] as String? ??
        json['referenceNumber'] as String? ??
        'PC-${json['id']}',
    residentId: json['resident_id'] as String? ?? json['residentId'] as String,
    residentName:
        json['resident_name'] as String? ?? json['residentName'] as String,
    contactNumber:
        json['contact_number'] as String? ?? json['contactNumber'] as String?,
    purokName: json['purok_name'] as String? ?? json['purokName'] as String?,
    childId: json['child_id'] as String? ?? json['childId'] as String?,
    childName: json['child_name'] as String? ?? json['childName'] as String?,
    type: ServiceRequestType.fromString(json['type'] as String?),
    notes: json['notes'] as String? ?? '',
    status: RequestStatus.fromString(json['status'] as String?),
    staffNotes: json['staff_notes'] as String? ?? json['staffNotes'] as String?,
    rejectionReason:
        json['rejection_reason'] as String? ??
        json['rejectionReason'] as String?,
    assignedStaffName:
        json['assigned_staff_name'] as String? ??
        json['assignedStaffName'] as String?,
    submissionDate:
        DateTime.tryParse(json['submission_date']?.toString() ?? '') ??
        DateTime.now(),
    lastUpdate:
        DateTime.tryParse(json['last_update']?.toString() ?? '') ??
        DateTime.now(),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'reference_number': referenceNumber,
    'resident_id': residentId,
    'resident_name': residentName,
    'contact_number': contactNumber,
    'purok_name': purokName,
    'child_id': childId,
    'child_name': childName,
    'type': type.name,
    'notes': notes,
    'status': status.name,
    'staff_notes': staffNotes,
    'rejection_reason': rejectionReason,
    'assigned_staff_name': assignedStaffName,
    'submission_date': submissionDate.toIso8601String(),
    'last_update': lastUpdate.toIso8601String(),
  };

  ServiceRequest copyWith({
    String? id,
    String? referenceNumber,
    String? residentId,
    String? residentName,
    String? contactNumber,
    String? purokName,
    String? childId,
    String? childName,
    ServiceRequestType? type,
    String? notes,
    RequestStatus? status,
    String? staffNotes,
    String? rejectionReason,
    String? assignedStaffName,
    DateTime? submissionDate,
    DateTime? lastUpdate,
  }) => ServiceRequest(
    id: id ?? this.id,
    referenceNumber: referenceNumber ?? this.referenceNumber,
    residentId: residentId ?? this.residentId,
    residentName: residentName ?? this.residentName,
    contactNumber: contactNumber ?? this.contactNumber,
    purokName: purokName ?? this.purokName,
    childId: childId ?? this.childId,
    childName: childName ?? this.childName,
    type: type ?? this.type,
    notes: notes ?? this.notes,
    status: status ?? this.status,
    staffNotes: staffNotes ?? this.staffNotes,
    rejectionReason: rejectionReason ?? this.rejectionReason,
    assignedStaffName: assignedStaffName ?? this.assignedStaffName,
    submissionDate: submissionDate ?? this.submissionDate,
    lastUpdate: lastUpdate ?? this.lastUpdate,
  );
}

enum AnnouncementPriority { normal, urgent, emergency }

class BarangayAnnouncement {
  final String id;
  final String title;
  final String content;
  final String category;
  final AnnouncementPriority priority;
  final String authorName;
  final bool isPublished;
  final DateTime createdAt;
  final DateTime? updatedAt;

  const BarangayAnnouncement({
    required this.id,
    required this.title,
    required this.content,
    required this.category,
    this.priority = AnnouncementPriority.normal,
    required this.authorName,
    this.isPublished = true,
    required this.createdAt,
    this.updatedAt,
  });

  factory BarangayAnnouncement.fromJson(Map<String, dynamic> json) =>
      BarangayAnnouncement(
        id: json['id'] as String,
        title: json['title'] as String,
        content: json['content'] as String,
        category: json['category'] as String? ?? 'General Notice',
        priority: AnnouncementPriority.values.firstWhere(
          (p) => p.name == json['priority'],
          orElse: () => AnnouncementPriority.normal,
        ),
        authorName:
            json['author_name'] as String? ??
            json['authorName'] as String? ??
            'Barangay Puyat Council',
        isPublished:
            json['is_published'] as bool? ??
            json['isPublished'] as bool? ??
            true,
        createdAt:
            DateTime.tryParse(json['created_at']?.toString() ?? '') ??
            DateTime.now(),
        updatedAt: json['updated_at'] != null
            ? DateTime.tryParse(json['updated_at'].toString())
            : null,
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'content': content,
    'category': category,
    'priority': priority.name,
    'author_name': authorName,
    'is_published': isPublished,
    'created_at': createdAt.toIso8601String(),
    'updated_at': updatedAt?.toIso8601String(),
  };

  BarangayAnnouncement copyWith({
    String? id,
    String? title,
    String? content,
    String? category,
    AnnouncementPriority? priority,
    String? authorName,
    bool? isPublished,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => BarangayAnnouncement(
    id: id ?? this.id,
    title: title ?? this.title,
    content: content ?? this.content,
    category: category ?? this.category,
    priority: priority ?? this.priority,
    authorName: authorName ?? this.authorName,
    isPublished: isPublished ?? this.isPublished,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
}
