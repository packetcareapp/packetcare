enum UserRole { parent, bhw, nurse, admin }

enum VaccineStatus { upcoming, due, completed, overdue }

enum AccountStatus { active, disabled, pending }

enum SyncStatus { synced, pending, failed, offline }

enum NotificationType { reminder, due, overdue, update, system }

extension UserRoleExt on UserRole {
  String get label {
    switch (this) {
      case UserRole.parent:
        return 'Parent';
      case UserRole.bhw:
        return 'Barangay Health Worker';
      case UserRole.nurse:
        return 'Nurse';
      case UserRole.admin:
        return 'Admin';
    }
  }

  String get value {
    switch (this) {
      case UserRole.parent:
        return 'parent';
      case UserRole.bhw:
        return 'bhw';
      case UserRole.nurse:
        return 'nurse';
      case UserRole.admin:
        return 'admin';
    }
  }

  static UserRole fromString(String? value) {
    switch (value?.toLowerCase()) {
      case 'bhw':
        return UserRole.bhw;
      case 'nurse':
        return UserRole.nurse;
      case 'admin':
        return UserRole.admin;
      case 'parent':
        return UserRole.parent;
      default:
        throw FormatException('Unknown user role: $value');
    }
  }
}

extension VaccineStatusExt on VaccineStatus {
  String get label {
    switch (this) {
      case VaccineStatus.upcoming:
        return 'Upcoming';
      case VaccineStatus.due:
        return 'Due';
      case VaccineStatus.completed:
        return 'Completed';
      case VaccineStatus.overdue:
        return 'Overdue';
    }
  }

  String get value {
    switch (this) {
      case VaccineStatus.upcoming:
        return 'upcoming';
      case VaccineStatus.due:
        return 'due';
      case VaccineStatus.completed:
        return 'completed';
      case VaccineStatus.overdue:
        return 'overdue';
    }
  }

  static VaccineStatus fromString(String value) {
    switch (value.toLowerCase()) {
      case 'due':
        return VaccineStatus.due;
      case 'completed':
        return VaccineStatus.completed;
      case 'overdue':
        return VaccineStatus.overdue;
      default:
        return VaccineStatus.upcoming;
    }
  }
}

class AppConstants {
  static const int dueWindowDays = 7;
  static const int minDoseIntervalDays =
      28; // WHO/DOH standard 4-week minimum interval between multi-dose series
  static const String onboardingCompleteKey = 'onboarding_complete';
  static const String authTokenKey = 'auth_token';
  static const String currentUserKey = 'current_user';
  static final RegExp phoneRegex = RegExp(r'^(09\d{9}|\+639\d{9})$');
}
