import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/constants.dart';
import '../models/models.dart';
import '../services/admin_otp_service.dart';
import '../services/auth_service.dart';
import '../services/notification_service.dart';
import '../services/sync_service.dart';

final authServiceProvider = Provider<AuthService>((ref) => AuthService());
final dataRepositoryProvider = Provider<DataRepository>(
  (ref) => DataRepository(),
);
final syncServiceProvider = Provider<SyncService>((ref) => SyncService());
final realtimePushStreamProvider = StreamProvider<AppNotification>((ref) {
  return NotificationService.pushStream;
});

final realtimePushObserverProvider = Provider<void>((ref) {
  ref.listen<AsyncValue<AppNotification>>(realtimePushStreamProvider, (
    previous,
    next,
  ) {
    next.whenData((notification) {
      ref.invalidate(notificationsProvider);
      if (notification.userId.isNotEmpty) {
        ref.invalidate(notificationsProvider(notification.userId));
      }

      final currentUser = ref.read(authStateProvider).value;
      if (currentUser != null) {
        ref.invalidate(notificationsProvider(currentUser.id));
      }
    });
  });
});

final realtimeDataChangeStreamProvider = StreamProvider<DataChangeEvent>((ref) {
  return ref.watch(dataRepositoryProvider).dataStream;
});

final realtimeDataSyncObserverProvider = Provider<void>((ref) {
  ref.listen<AsyncValue<DataChangeEvent>>(realtimeDataChangeStreamProvider, (
    previous,
    next,
  ) {
    next.whenData((event) {
      switch (event.type) {
        case DataChangeType.child:
          ref.invalidate(childrenProvider);
          if (event.id != null) {
            ref.invalidate(childProvider(event.id!));
          }
          ref.invalidate(defaultersProvider);
          ref.invalidate(coverageStatsProvider);
          ref.invalidate(municipalCoverageProvider);
          break;
        case DataChangeType.schedule:
        case DataChangeType.record:
          ref.invalidate(childrenProvider);
          ref.invalidate(defaultersProvider);
          ref.invalidate(coverageStatsProvider);
          ref.invalidate(municipalCoverageProvider);
          if (event.id != null) {
            ref.invalidate(schedulesProvider(event.id!));
            ref.invalidate(amendmentsProvider(event.id!));
            ref.invalidate(childProvider(event.id!));
          }
          break;
        case DataChangeType.notification:
          ref.invalidate(notificationsProvider);
          final currentUser = ref.read(authStateProvider).value;
          if (currentUser != null) {
            ref.invalidate(notificationsProvider(currentUser.id));
          }
          break;
        case DataChangeType.purok:
          ref.invalidate(puroksProvider);
          ref.invalidate(childrenProvider);
          break;
        case DataChangeType.user:
          ref.invalidate(usersProvider);
          ref.invalidate(parentDirectoryProvider);
          break;
        case DataChangeType.request:
          ref.invalidate(serviceRequestsProvider);
          break;
        case DataChangeType.announcement:
          ref.invalidate(announcementsProvider);
          break;
        case DataChangeType.all:
          ref.invalidate(childrenProvider);
          ref.invalidate(defaultersProvider);
          ref.invalidate(coverageStatsProvider);
          ref.invalidate(puroksProvider);
          ref.invalidate(notificationsProvider);
          final curUser = ref.read(authStateProvider).value;
          if (curUser != null) {
            ref.invalidate(notificationsProvider(curUser.id));
          }
          ref.invalidate(municipalCoverageProvider);
          ref.invalidate(serviceRequestsProvider);
          ref.invalidate(announcementsProvider);
          break;
      }
    });
  });
});

final initialThemeModeProvider = Provider<ThemeMode>((ref) => ThemeMode.system);

final themeModeProvider = StateNotifierProvider<ThemeModeNotifier, ThemeMode>(
  (ref) => ThemeModeNotifier(initialMode: ref.watch(initialThemeModeProvider)),
);

class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  ThemeModeNotifier({ThemeMode initialMode = ThemeMode.system})
    : super(initialMode) {
    _loadTheme();
  }

  static const String storageKey = 'paketcare_theme_mode';
  bool _hasUserSelection = false;

  static ThemeMode modeFromStoredValue(String? saved) {
    return switch (saved) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(storageKey);

    if (_hasUserSelection) return;

    state = modeFromStoredValue(saved);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _hasUserSelection = true;
    state = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(storageKey, mode.name);
  }
}

final adminOtpServiceProvider = Provider<AdminOtpService>(
  (ref) => AdminOtpService(),
);

/// True once an administrator has confirmed this session's sign-in code.
/// Kept in memory only, so every app start asks again (production also
/// checks the server, which is the real gate).
final adminOtpVerifiedProvider = StateProvider<bool>((ref) => false);

final authStateProvider =
    StateNotifierProvider<AuthNotifier, AsyncValue<AppUser?>>((ref) {
      return AuthNotifier(ref);
    });

class AuthNotifier extends StateNotifier<AsyncValue<AppUser?>> {
  AuthNotifier(this._ref) : super(const AsyncValue.loading()) {
    _init();
  }

  final Ref _ref;

  AuthService get _auth => _ref.read(authServiceProvider);

  Future<void> _init() async {
    try {
      if (kIsWeb && Uri.base.path == '/reset-password') {
        state = const AsyncValue.data(null);
        return;
      }

      final user = await _auth.getCurrentUser().timeout(
        const Duration(seconds: 2),
      );
      if (user != null) {
        NotificationService.subscribeToUser(user.id);
      }
      state = AsyncValue.data(user);
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
    }
  }

  void _resetAdminVerification() {
    _ref.read(adminOtpVerifiedProvider.notifier).state = false;
    _ref.read(adminOtpServiceProvider).reset();
  }

  Future<void> login(String emailOrUsername, String password) async {
    _resetAdminVerification();
    state = const AsyncValue.loading();
    try {
      final user = await _auth.login(
        emailOrUsername: emailOrUsername,
        password: password,
      );
      NotificationService.subscribeToUser(user.id);
      state = AsyncValue.data(user);
    } catch (e, st) {
      state = e is MissingAccountProfileException
          ? const AsyncValue.data(null)
          : AsyncValue.error(e, st);
      rethrow;
    }
  }

  Future<AppUser> recoverMissingProfile({
    required String fullName,
    required String contactNumber,
    required UserRole role,
    required String barangayId,
    required String purokId,
  }) async {
    try {
      final user = await _auth.recoverMissingProfile(
        fullName: fullName,
        contactNumber: contactNumber,
        role: role,
        barangayId: barangayId,
        purokId: purokId,
      );
      if (user.status != AccountStatus.active) {
        state = const AsyncValue.data(null);
        return user;
      }
      NotificationService.subscribeToUser(user.id);
      state = AsyncValue.data(user);
      return user;
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
      rethrow;
    }
  }

  /// Returns the new account. A staff account awaiting approval is not
  /// signed in (state stays signed out).
  Future<AppUser> register({
    required String fullName,
    required String contactNumber,
    required String emailOrUsername,
    required String password,
    required UserRole role,
    required String barangayId,
    required String purokId,
  }) async {
    state = const AsyncValue.loading();
    try {
      final user = await _auth.register(
        fullName: fullName,
        contactNumber: contactNumber,
        emailOrUsername: emailOrUsername,
        password: password,
        role: role,
        barangayId: barangayId,
        purokId: purokId,
      );
      if (user.status != AccountStatus.active) {
        state = const AsyncValue.data(null);
        return user;
      }
      NotificationService.subscribeToUser(user.id);
      state = AsyncValue.data(user);
      return user;
    } catch (e, st) {
      state = e is EmailConfirmationRequiredException
          ? const AsyncValue.data(null)
          : AsyncValue.error(e, st);
      rethrow;
    }
  }

  Future<void> logout() async {
    _resetAdminVerification();
    await _auth.logout();
    await NotificationService.unsubscribe();
    state = const AsyncValue.data(null);
  }

  Future<void> updateProfile(AppUser user) async {
    final updated = await _auth.updateProfile(user);
    state = AsyncValue.data(updated);
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await _auth.changePassword(
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
  }
}

final childProvider = FutureProvider.family<Child?, String>((ref, id) {
  return ref.read(dataRepositoryProvider).getChild(id);
});

final childrenProvider = FutureProvider.family<List<Child>, ChildFilter>((
  ref,
  filter,
) {
  return ref
      .read(dataRepositoryProvider)
      .getChildren(
        parentId: filter.parentId,
        barangayId: filter.barangayId,
        status: filter.status,
      );
});

class ChildFilter {
  final String? parentId;
  final String? barangayId;
  final VaccineStatus? status;

  const ChildFilter({this.parentId, this.barangayId, this.status});

  @override
  bool operator ==(Object other) =>
      other is ChildFilter &&
      other.parentId == parentId &&
      other.barangayId == barangayId &&
      other.status == status;

  @override
  int get hashCode => Object.hash(parentId, barangayId, status);
}

final schedulesProvider =
    FutureProvider.family<List<ImmunizationSchedule>, String>((ref, childId) {
      return ref.read(dataRepositoryProvider).getSchedules(childId);
    });

final notificationsProvider =
    FutureProvider.family<List<AppNotification>, String>((ref, userId) {
      return ref.read(dataRepositoryProvider).getNotifications(userId);
    });

final defaultersProvider = FutureProvider.family<List<DefaulterEntry>, String?>(
  (ref, barangayId) {
    return ref
        .read(dataRepositoryProvider)
        .getDefaulters(barangayId: barangayId);
  },
);

final coverageStatsProvider = FutureProvider<CoverageStats>((ref) {
  return ref.read(dataRepositoryProvider).getCoverageStats();
});

final usersProvider = FutureProvider.family<List<AppUser>, UserRole?>((
  ref,
  role,
) {
  return ref.read(dataRepositoryProvider).getUsers(role: role);
});

final parentDirectoryProvider = FutureProvider<List<AppUser>>((ref) {
  return ref.read(dataRepositoryProvider).getParentDirectory();
});

final syncStatusProvider = FutureProvider<SyncStatus>((ref) {
  return ref.read(syncServiceProvider).getSyncStatus();
});

final barangaysProvider = FutureProvider.family<List<Barangay>, String?>((
  ref,
  municipalityId,
) {
  return ref
      .read(dataRepositoryProvider)
      .getBarangays(municipalityId: municipalityId);
});

final municipalitiesProvider = FutureProvider<List<Municipality>>((ref) {
  return ref.read(dataRepositoryProvider).getMunicipalities();
});

final municipalCoverageProvider = FutureProvider<List<MunicipalCoverage>>((
  ref,
) {
  return ref.read(dataRepositoryProvider).getMunicipalCoverage();
});

final municipalRoadmapProvider =
    FutureProvider.family<List<RoadmapMilestone>, String>((
      ref,
      municipalityId,
    ) {
      return ref
          .read(dataRepositoryProvider)
          .getMunicipalRoadmap(municipalityId);
    });

final puroksProvider = FutureProvider.family<List<Purok>, String?>((
  ref,
  barangayId,
) {
  return ref.read(dataRepositoryProvider).getPuroks(barangayId: barangayId);
});

class ServiceRequestFilter {
  final String? residentId;
  final RequestStatus? status;

  const ServiceRequestFilter({this.residentId, this.status});

  @override
  bool operator ==(Object other) =>
      other is ServiceRequestFilter &&
      other.residentId == residentId &&
      other.status == status;

  @override
  int get hashCode => Object.hash(residentId, status);
}

final serviceRequestsProvider =
    FutureProvider.family<List<ServiceRequest>, ServiceRequestFilter>((
      ref,
      filter,
    ) {
      return ref
          .read(dataRepositoryProvider)
          .getServiceRequests(
            residentId: filter.residentId,
            status: filter.status,
          );
    });

final announcementsProvider =
    FutureProvider.family<List<BarangayAnnouncement>, bool>((
      ref,
      publishedOnly,
    ) {
      return ref
          .read(dataRepositoryProvider)
          .getAnnouncements(publishedOnly: publishedOnly);
    });

/// Per-dose vaccine catalog (built from the configurable program).
final vaccinesProvider = FutureProvider<List<Vaccine>>((ref) {
  return ref.read(dataRepositoryProvider).getVaccines();
});

/// Vaccination amendment audit trail for one child, newest first.
final amendmentsProvider =
    FutureProvider.family<List<VaccinationAmendment>, String>((ref, childId) {
      return ref.read(dataRepositoryProvider).getAmendments(childId);
    });
