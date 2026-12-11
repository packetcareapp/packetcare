import '../config/constants.dart';
import '../models/models.dart';

/// Operations in the Child Immunization Module (spec §4 permission matrix).
enum ImmunizationAction {
  viewChild,
  createChild,
  updateChild,
  deleteChild,
  viewRecord,
  createInitialRecord,
  recordAdministration,
  amendVaccination,
  viewSchedule,
}

class PermissionDeniedException implements Exception {
  final String message;
  const PermissionDeniedException(this.message);

  @override
  String toString() => message;
}

/// Thrown when a vaccination entry fails dose, vaccine or date validation.
class VaccinationValidationException implements Exception {
  final String message;
  const VaccinationValidationException(this.message);

  @override
  String toString() => message;
}

/// The single source of truth for who may do what with child and
/// immunization data. The repository checks it on every write, so a hidden
/// button is never the only protection. The same rules are mirrored in the
/// Supabase RLS policies (supabase/migrations).
///
/// | Function                       | Parent | BHW | Nurse | Admin (RHU) |
/// |--------------------------------|--------|-----|-------|-------------|
/// | View child / record / schedule | own    | yes | yes   | yes         |
/// | Create child profile           | no     | yes | no    | no          |
/// | Update child information       | no     | yes | no    | no          |
/// | Delete child profile           | no     | no  | no    | no          |
/// | Create initial record          | no     | yes | no    | no          |
/// | Record vaccine administration  | no     | no  | yes   | no          |
/// | Update vaccination details     | no     | no  | yes*  | no          |
///
/// *Amendments need a reason and are written to the audit trail.
/// The RHU Admin is a read-only oversight role for clinical data.
class ImmunizationPermissions {
  const ImmunizationPermissions._();

  static bool can(UserRole role, ImmunizationAction action) {
    switch (action) {
      case ImmunizationAction.viewChild:
      case ImmunizationAction.viewRecord:
      case ImmunizationAction.viewSchedule:
        return true; // Parents are further limited to their own children.
      case ImmunizationAction.createChild:
      case ImmunizationAction.updateChild:
      case ImmunizationAction.createInitialRecord:
        return role == UserRole.bhw;
      case ImmunizationAction.recordAdministration:
      case ImmunizationAction.amendVaccination:
        return role == UserRole.nurse;
      case ImmunizationAction.deleteChild:
        return false;
    }
  }

  /// Whether [user] may view [child]: parents only see their own children.
  static bool canViewChild(AppUser user, Child child) {
    if (user.role == UserRole.parent) return child.parentId == user.id;
    return true;
  }

  static void ensure(AppUser? actor, ImmunizationAction action) {
    if (actor == null) {
      throw const PermissionDeniedException('You must be signed in.');
    }
    if (!can(actor.role, action)) {
      throw PermissionDeniedException(
        '${actor.role.label} accounts are not allowed to ${_describe(action)}.',
      );
    }
  }

  static String _describe(ImmunizationAction action) {
    switch (action) {
      case ImmunizationAction.viewChild:
        return 'view child information';
      case ImmunizationAction.createChild:
        return 'create child profiles';
      case ImmunizationAction.updateChild:
        return 'update child information';
      case ImmunizationAction.deleteChild:
        return 'delete child profiles';
      case ImmunizationAction.viewRecord:
        return 'view immunization records';
      case ImmunizationAction.createInitialRecord:
        return 'create immunization records';
      case ImmunizationAction.recordAdministration:
        return 'record vaccine administration';
      case ImmunizationAction.amendVaccination:
        return 'amend vaccination entries';
      case ImmunizationAction.viewSchedule:
        return 'view vaccination schedules';
    }
  }
}
