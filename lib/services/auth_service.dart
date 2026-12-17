import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../config/app_config.dart';
import '../config/constants.dart';
import '../data/locations/location_data.dart';
import '../data/mock/mock_data.dart';
import '../models/models.dart';
import 'immunization_permissions.dart';
import 'immunization_schedule_service.dart';
import 'notification_service.dart';

export 'immunization_permissions.dart'
    show
        ImmunizationAction,
        ImmunizationPermissions,
        PermissionDeniedException,
        VaccinationValidationException;

enum DataChangeType {
  child,
  schedule,
  record,
  notification,
  purok,
  user,
  request,
  announcement,
  all,
}

class DataChangeEvent {
  final DataChangeType type;
  final String? id;
  final DateTime timestamp;

  DataChangeEvent(this.type, [this.id]) : timestamp = DateTime.now();

  @override
  String toString() =>
      'DataChangeEvent(type: $type, id: $id, timestamp: $timestamp)';
}

bool isRoleAllowedForPlatform(UserRole role, {required bool isWebPlatform}) {
  return isWebPlatform ? role != UserRole.parent : role == UserRole.parent;
}

class PlatformRoleAccessException implements Exception {
  const PlatformRoleAccessException({
    required this.role,
    required this.isWebPlatform,
  });

  final UserRole role;
  final bool isWebPlatform;

  String get message => isWebPlatform
      ? 'Parent accounts can only sign in to the PacketCare mobile app. '
            'Open the Android app and sign in there.'
      : 'Staff accounts can only sign in to the PacketCare web system. '
            'Open the Flutter web system and sign in there.';

  @override
  String toString() => message;
}

class EmailConfirmationRequiredException implements Exception {
  const EmailConfirmationRequiredException();

  @override
  String toString() =>
      'Check your email for a confirmation link before signing in.';
}

class MissingAccountProfileException implements Exception {
  const MissingAccountProfileException();

  @override
  String toString() =>
      'Your account exists, but its PacketCare profile is missing. '
      'Contact the system administrator to recover it.';
}

class AuthService {
  AuthService({bool? isWebPlatform}) : _isWebPlatform = isWebPlatform ?? kIsWeb;

  final _uuid = const Uuid();
  final bool _isWebPlatform;

  bool get isWebPlatform => _isWebPlatform;

  static bool isProfileAccessDenied(Object error) {
    final message = error.toString().toLowerCase();
    return message.contains('42501') ||
        (message.contains('row-level security') && message.contains('users'));
  }

  static bool isMissingAccountProfile(Object error) {
    if (error is PostgrestException) return error.code == 'PGRST116';
    return error.toString().toLowerCase().contains('pgrst116');
  }

  static Map<String, dynamic> signupMetadata({
    required String fullName,
    required String contactNumber,
    required String emailOrUsername,
    required UserRole role,
    required String barangayId,
    required String purokId,
  }) {
    final isEmail = emailOrUsername.contains('@');
    return {
      'packetcare_self_registration': true,
      'full_name': fullName,
      'contact_number': contactNumber,
      'username': isEmail ? null : emailOrUsername,
      'role': role.value,
      'barangay_id': barangayId,
      'purok_id': purokId,
    };
  }

  static Map<String, dynamic> profileRecoveryPayload({
    required String authUserId,
    required String? authEmail,
    required String fullName,
    required String contactNumber,
    required UserRole role,
    required String barangayId,
    required String purokId,
  }) {
    if (!const {UserRole.parent, UserRole.bhw, UserRole.nurse}.contains(role)) {
      throw ArgumentError.value(role, 'role', 'Cannot self-create this role.');
    }

    final normalizedEmail = authEmail?.trim();
    return {
      'id': authUserId,
      'full_name': fullName.trim(),
      'email':
          normalizedEmail != null &&
              normalizedEmail.isNotEmpty &&
              !normalizedEmail.toLowerCase().endsWith('@paketcare.local')
          ? normalizedEmail
          : null,
      'username': null,
      'contact_number': contactNumber.trim(),
      'role': role.value,
      'status': role == UserRole.parent ? 'active' : 'pending',
      'barangay_id': barangayId,
      'purok_id': purokId,
    };
  }

  Future<SharedPreferences> get _prefs async => SharedPreferences.getInstance();

  Future<bool> isOnboardingComplete() async {
    try {
      final prefs = await _prefs.timeout(
        const Duration(seconds: 2),
        onTimeout: () => SharedPreferences.getInstance(),
      );
      return prefs.getBool(AppConstants.onboardingCompleteKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> setOnboardingComplete() async {
    try {
      final prefs = await _prefs;
      await prefs.setBool(AppConstants.onboardingCompleteKey, true);
    } catch (_) {}
  }

  Future<AppUser?> getCurrentUser() async {
    final prefs = await _prefs.timeout(
      const Duration(seconds: 2),
      onTimeout: () => SharedPreferences.getInstance(),
    );

    if (AppConfig.useMockData) {
      final json = prefs.getString(AppConstants.currentUserKey);
      if (json == null) return null;

      late final AppUser user;
      try {
        user = AppUser.fromJson(jsonDecode(json) as Map<String, dynamic>);
      } catch (_) {
        return null;
      }
      try {
        _ensureRoleAllowed(user.role);
      } on PlatformRoleAccessException {
        await prefs.remove(AppConstants.currentUserKey);
        rethrow;
      }
      return user;
    }

    if (!AppConfig.isSupabaseConfigured) {
      await prefs.remove(AppConstants.currentUserKey);
      return null;
    }

    final client = Supabase.instance.client;
    final authUser = client.auth.currentUser;
    if (authUser == null) {
      await prefs.remove(AppConstants.currentUserKey);
      return null;
    }

    Map<String, dynamic>? profile;
    try {
      profile = await client
          .from('users')
          .select()
          .eq('id', authUser.id)
          .maybeSingle();
    } on PostgrestException catch (error) {
      if (isProfileAccessDenied(error)) {
        await client.auth.signOut();
        await prefs.remove(AppConstants.currentUserKey);
        return null;
      }
      rethrow;
    }
    if (profile == null) {
      await prefs.remove(AppConstants.currentUserKey);
      throw const MissingAccountProfileException();
    }

    final user = AppUser.fromJson(profile);
    try {
      _ensureActive(user);
      _ensureRoleAllowed(user.role);
    } catch (_) {
      await client.auth.signOut();
      await prefs.remove(AppConstants.currentUserKey);
      rethrow;
    }

    await _saveUser(user);
    return user;
  }

  Future<void> _saveUser(AppUser user) async {
    final prefs = await _prefs;
    await prefs.setString(
      AppConstants.currentUserKey,
      jsonEncode(user.toJson()),
    );
  }

  Future<void> logout() async {
    final prefs = await _prefs;
    await prefs.remove(AppConstants.currentUserKey);
    if (AppConfig.isSupabaseConfigured) {
      await Supabase.instance.client.auth.signOut();
    }
  }

  Future<AppUser> login({
    required String emailOrUsername,
    required String password,
  }) async {
    const invalid = 'Invalid email/username or password';
    if (AppConfig.useMockData) {
      // Demo build: accounts must be typed in exactly; no shortcuts.
      await Future.delayed(const Duration(milliseconds: 300));
      final q = emailOrUsername.toLowerCase().trim();
      final user = MockData.users
          .where(
            (u) =>
                u.email?.toLowerCase() == q || u.username?.toLowerCase() == q,
          )
          .firstOrNull;
      if (user == null) throw Exception(invalid);
      final prefs = await _prefs;
      final expected =
          prefs.getString('mock_password_${user.id}') ?? MockData.demoPassword;
      if (password != expected) throw Exception(invalid);
      _ensureActive(user);
      _ensureRoleAllowed(user.role);
      await _saveUser(user);
      return user;
    }
    if (!AppConfig.isSupabaseConfigured) {
      throw Exception(
        'PacketCare server is not configured for this build. '
        'Contact the system administrator.',
      );
    }

    final client = Supabase.instance.client;
    try {
      await client.auth.signInWithPassword(
        email: emailOrUsername.contains('@')
            ? emailOrUsername.trim()
            : '${emailOrUsername.trim()}@paketcare.local',
        password: password,
      );
    } on AuthException {
      throw Exception(invalid);
    }
    Map<String, dynamic> profile;
    try {
      profile = await client
          .from('users')
          .select()
          .eq('id', client.auth.currentUser!.id)
          .single();
    } on PostgrestException catch (error) {
      if (isMissingAccountProfile(error)) {
        final prefs = await _prefs;
        await prefs.remove(AppConstants.currentUserKey);
        throw const MissingAccountProfileException();
      }
      if (isProfileAccessDenied(error)) {
        await client.auth.signOut();
        final prefs = await _prefs;
        await prefs.remove(AppConstants.currentUserKey);
        throw Exception(
          'Your account profile is unavailable. Sign out completely, then contact the system administrator.',
        );
      }
      rethrow;
    }
    final user = AppUser.fromJson(profile);
    try {
      _ensureActive(user);
      _ensureRoleAllowed(user.role);
    } catch (_) {
      await client.auth.signOut();
      final prefs = await _prefs;
      await prefs.remove(AppConstants.currentUserKey);
      rethrow;
    }
    await _saveUser(user);
    return user;
  }

  /// Pending (unapproved) and disabled accounts cannot sign in.
  static void _ensureActive(AppUser user) {
    switch (user.status) {
      case AccountStatus.pending:
        throw Exception(
          'Your account is awaiting approval by the RHU administrator.',
        );
      case AccountStatus.disabled:
        throw Exception(
          'This account has been disabled. Contact the RHU administrator.',
        );
      case AccountStatus.active:
        return;
    }
  }

  void _ensureRoleAllowed(UserRole role) {
    if (!isRoleAllowedForPlatform(role, isWebPlatform: _isWebPlatform)) {
      throw PlatformRoleAccessException(
        role: role,
        isWebPlatform: _isWebPlatform,
      );
    }
  }

  Future<AppUser> register({
    required String fullName,
    required String contactNumber,
    required String emailOrUsername,
    required String password,
    required UserRole role,
    required String barangayId,
    required String purokId,
    bool createdByAdmin = false,
  }) async {
    _ensureRoleAllowed(role);
    if (role == UserRole.admin && !createdByAdmin) {
      throw Exception('Admin accounts cannot be created through registration');
    }
    if (createdByAdmin && role == UserRole.parent) {
      throw Exception('Administrators can only create staff accounts.');
    }
    // Parents are active at once. Self-registered staff wait for admin
    // approval; accounts created by an administrator are active.
    final status = role == UserRole.parent || createdByAdmin
        ? AccountStatus.active
        : AccountStatus.pending;

    if (AppConfig.useMockData) {
      await Future.delayed(const Duration(milliseconds: 800));
      final barangay =
          LocationData.barangayById(barangayId) ??
          MockData.barangays.firstWhere((b) => b.id == barangayId);
      final purok =
          LocationData.purokById(purokId) ??
          MockData.puroks.firstWhere((p) => p.id == purokId);
      final user = AppUser(
        id: _uuid.v4(),
        fullName: fullName,
        email: emailOrUsername.contains('@') ? emailOrUsername : null,
        username: emailOrUsername.contains('@') ? null : emailOrUsername,
        contactNumber: contactNumber,
        role: role,
        municipalityId: barangay.municipalityId,
        barangayId: barangayId,
        purokId: purokId,
        municipalityName: barangay.municipality,
        barangayName: barangay.name,
        purokName: purok.name,
        status: status,
        createdAt: DateTime.now(),
      );
      MockData.users.add(user);
      final prefs = await _prefs;
      await prefs.setString('mock_password_${user.id}', password);
      // Only a parent signing themselves up is signed in straight away.
      if (!createdByAdmin && status == AccountStatus.active) {
        await _saveUser(user);
      }
      return user;
    }
    if (!AppConfig.isSupabaseConfigured) {
      throw Exception('PacketCare server is not configured for this build.');
    }

    if (createdByAdmin) {
      // Done server-side so the admin's own session is untouched and the
      // service-role key never reaches the app.
      final res = await Supabase.instance.client.functions.invoke(
        'admin-create-user',
        body: {
          'full_name': fullName,
          'contact_number': contactNumber,
          'email': emailOrUsername.contains('@')
              ? emailOrUsername
              : '$emailOrUsername@paketcare.local',
          'username': emailOrUsername.contains('@') ? null : emailOrUsername,
          'password': password,
          'role': role.value,
          'barangay_id': barangayId,
          'purok_id': purokId,
        },
      );
      if (res.status != 200) {
        throw Exception(
          (res.data is Map ? res.data['error'] : null) ??
              'Could not create the account.',
        );
      }
      return AppUser.fromJson(
        Map<String, dynamic>.from(res.data['user'] as Map),
      );
    }

    final email = emailOrUsername.contains('@')
        ? emailOrUsername
        : '$emailOrUsername@paketcare.local';
    final authResponse = await Supabase.instance.client.auth.signUp(
      email: email,
      password: password,
      data: signupMetadata(
        fullName: fullName,
        contactNumber: contactNumber,
        emailOrUsername: emailOrUsername,
        role: role,
        barangayId: barangayId,
        purokId: purokId,
      ),
    );
    final authUser = authResponse.user;
    if (authUser == null) {
      throw StateError('Could not complete registration. Please try again.');
    }
    if (authResponse.session == null) {
      throw const EmailConfirmationRequiredException();
    }
    final profile = await Supabase.instance.client
        .from('users')
        .select()
        .eq('id', authUser.id)
        .single();
    final user = AppUser.fromJson(profile);
    if (user.status != AccountStatus.active) {
      // Awaiting approval: no session until an admin activates the account.
      await Supabase.instance.client.auth.signOut();
      return user;
    }
    await _saveUser(user);
    return user;
  }

  Future<AppUser> recoverMissingProfile({
    required String fullName,
    required String contactNumber,
    required UserRole role,
    required String barangayId,
    required String purokId,
  }) async {
    _ensureRoleAllowed(role);
    if (role == UserRole.admin) {
      throw ArgumentError.value(role, 'role', 'Cannot self-create this role.');
    }
    if (!AppConstants.phoneRegex.hasMatch(contactNumber.trim())) {
      throw ArgumentError.value(
        contactNumber,
        'contactNumber',
        'Enter a valid mobile number.',
      );
    }
    if (fullName.trim().isEmpty) {
      throw ArgumentError.value(fullName, 'fullName', 'Name is required.');
    }
    if (!AppConfig.isSupabaseConfigured) {
      throw Exception('PacketCare server is not configured for this build.');
    }

    final client = Supabase.instance.client;
    final authUser = client.auth.currentUser;
    if (authUser == null) {
      throw StateError(
        'Your sign-in has expired. Sign in again to recover your profile.',
      );
    }

    final existing = await client
        .from('users')
        .select()
        .eq('id', authUser.id)
        .maybeSingle();
    final profile =
        existing ??
        await client
            .from('users')
            .insert(
              profileRecoveryPayload(
                authUserId: authUser.id,
                authEmail: authUser.email,
                fullName: fullName,
                contactNumber: contactNumber,
                role: role,
                barangayId: barangayId,
                purokId: purokId,
              ),
            )
            .select()
            .single();

    final user = AppUser.fromJson(profile);
    _ensureRoleAllowed(user.role);
    if (user.status == AccountStatus.disabled) {
      await client.auth.signOut();
      final prefs = await _prefs;
      await prefs.remove(AppConstants.currentUserKey);
      _ensureActive(user);
    }
    if (user.status != AccountStatus.active) {
      await client.auth.signOut();
      final prefs = await _prefs;
      await prefs.remove(AppConstants.currentUserKey);
      return user;
    }

    await _saveUser(user);
    return user;
  }

  Future<void> resetPassword(String email) async {
    if (AppConfig.useMockData) {
      await Future.delayed(const Duration(milliseconds: 600));
      return;
    }
    if (!AppConfig.isSupabaseConfigured) {
      throw Exception('PacketCare server is not configured for this build.');
    }
    await Supabase.instance.client.auth.resetPasswordForEmail(
      email,
      redirectTo: AppConfig.passwordRecoveryRedirectUrl,
    );
  }

  Future<void> updatePassword({required String newPassword}) async {
    if (AppConfig.useMockData) {
      await Future.delayed(const Duration(milliseconds: 500));
      return;
    }
    if (!AppConfig.isSupabaseConfigured) {
      throw Exception('PacketCare server is not configured for this build.');
    }
    await Supabase.instance.client.auth.updateUser(
      UserAttributes(password: newPassword),
    );
  }

  Future<AppUser> updateProfile(AppUser user) async {
    if (AppConfig.useMockData) {
      final index = MockData.users.indexWhere((u) => u.id == user.id);
      if (index != -1) {
        MockData.users[index] = user;
      }
    } else {
      if (!AppConfig.isSupabaseConfigured) {
        throw Exception('PacketCare server is not configured for this build.');
      }
      await Supabase.instance.client
          .from('users')
          .update({
            'full_name': user.fullName,
            'contact_number': user.contactNumber,
            'purok_id': user.purokId,
          })
          .eq('id', user.id);
    }
    await _saveUser(user);
    return user;
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (!AppConfig.useMockData && !AppConfig.isSupabaseConfigured) {
      throw Exception('PacketCare server is not configured for this build.');
    }

    final user = await getCurrentUser();
    if (user == null) throw Exception('User not logged in');

    if (AppConfig.useMockData) {
      await Future.delayed(const Duration(milliseconds: 500));
      final prefs = await _prefs;
      final storedPw =
          prefs.getString('mock_password_${user.id}') ?? MockData.demoPassword;
      if (currentPassword != storedPw) {
        throw Exception('Current password is incorrect');
      }
      await prefs.setString('mock_password_${user.id}', newPassword);
      return;
    }
    if (!AppConfig.isSupabaseConfigured) {
      throw Exception('PacketCare server is not configured for this build.');
    }

    await Supabase.instance.client.auth.updateUser(
      UserAttributes(password: newPassword),
    );
  }
}

class DataRepository {
  final _uuid = const Uuid();

  static final StreamController<DataChangeEvent> _dataStreamController =
      StreamController<DataChangeEvent>.broadcast();

  Stream<DataChangeEvent> get dataStream => _dataStreamController.stream;

  void notifyDataChanged(DataChangeType type, [String? id]) {
    if (!_dataStreamController.isClosed) {
      _dataStreamController.add(DataChangeEvent(type, id));
    }
  }

  // Storage keys for persistent local storage
  static const String _persistedChildrenKey = 'paketcare_persisted_children_v1';
  static const String _persistedSchedulesKey =
      'paketcare_persisted_schedules_v1';
  static const String _persistedRecordsKey = 'paketcare_persisted_records_v1';
  static const String _persistedNotificationsKey =
      'paketcare_persisted_notifications_v1';

  static const String _persistedRequestsKey = 'paketcare_persisted_requests_v1';
  static const String _persistedAnnouncementsKey =
      'paketcare_persisted_announcements_v1';
  static const String _persistedAmendmentsKey =
      'paketcare_persisted_amendments_v1';

  static bool _hasLoadedPersistedData = false;
  static RealtimeChannel? _supabaseRealtimeChannel;

  void _requireSupabase() {
    if (!AppConfig.isSupabaseConfigured) {
      throw Exception('PacketCare server is not configured for this build.');
    }
  }

  Future<void> loadPersistedData() async {
    if (!AppConfig.useMockData) {
      subscribeToSupabaseRealtimeData();
      return;
    }
    try {
      final prefs = await SharedPreferences.getInstance();

      // 1. Children
      final rawChildren = prefs.getString(_persistedChildrenKey);
      if (rawChildren != null && rawChildren.isNotEmpty) {
        final decoded = jsonDecode(rawChildren) as List<dynamic>;
        MockData.children.clear();
        for (final item in decoded) {
          MockData.children.add(
            Child.fromJson(Map<String, dynamic>.from(item as Map)),
          );
        }
      }

      // 2. Schedules
      final rawSchedules = prefs.getString(_persistedSchedulesKey);
      if (rawSchedules != null && rawSchedules.isNotEmpty) {
        final decodedMap = jsonDecode(rawSchedules) as Map<String, dynamic>;
        MockData.childSchedules.clear();
        decodedMap.forEach((childId, listRaw) {
          final list = (listRaw as List<dynamic>)
              .map(
                (s) => ImmunizationSchedule.fromJson(
                  Map<String, dynamic>.from(s as Map),
                ),
              )
              .toList();
          MockData.childSchedules[childId] = list;
        });
      }

      // 3. Records
      final rawRecords = prefs.getString(_persistedRecordsKey);
      if (rawRecords != null && rawRecords.isNotEmpty) {
        final decoded = jsonDecode(rawRecords) as List<dynamic>;
        MockData.records.clear();
        for (final item in decoded) {
          MockData.records.add(
            ImmunizationRecord.fromJson(Map<String, dynamic>.from(item as Map)),
          );
        }
      }

      // 4. Notifications
      final rawNotifs = prefs.getString(_persistedNotificationsKey);
      if (rawNotifs != null && rawNotifs.isNotEmpty) {
        final decoded = jsonDecode(rawNotifs) as List<dynamic>;
        MockData.notifications.clear();
        for (final item in decoded) {
          MockData.notifications.add(
            AppNotification.fromJson(Map<String, dynamic>.from(item as Map)),
          );
        }
      }

      // 5. Custom Puroks — puroks are fixed to 7 for Barangay Puyat; skip restore.

      // 6. Service Requests
      final rawRequests = prefs.getString(_persistedRequestsKey);
      if (rawRequests != null && rawRequests.isNotEmpty) {
        final decoded = jsonDecode(rawRequests) as List<dynamic>;
        MockData.serviceRequests.clear();
        for (final item in decoded) {
          MockData.serviceRequests.add(
            ServiceRequest.fromJson(Map<String, dynamic>.from(item as Map)),
          );
        }
      }

      // 7. Announcements
      final rawAnnouncements = prefs.getString(_persistedAnnouncementsKey);
      if (rawAnnouncements != null && rawAnnouncements.isNotEmpty) {
        final decoded = jsonDecode(rawAnnouncements) as List<dynamic>;
        MockData.announcements.clear();
        for (final item in decoded) {
          MockData.announcements.add(
            BarangayAnnouncement.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          );
        }
      }

      // 8. Vaccination amendment audit trail
      final rawAmendments = prefs.getString(_persistedAmendmentsKey);
      if (rawAmendments != null && rawAmendments.isNotEmpty) {
        final decoded = jsonDecode(rawAmendments) as List<dynamic>;
        MockData.amendments.clear();
        for (final item in decoded) {
          MockData.amendments.add(
            VaccinationAmendment.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          );
        }
      }

      _hasLoadedPersistedData = true;
      subscribeToSupabaseRealtimeData();
    } catch (_) {
      // In test or initial environments where SharedPreferences channel isn't bound,
      // fallback smoothly to in-memory MockData.
      _hasLoadedPersistedData = true;
    }
  }

  Future<void> _persistChildrenLocally() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = jsonEncode(
        MockData.children.map((c) => c.toJson()).toList(),
      );
      await prefs.setString(_persistedChildrenKey, data);
    } catch (_) {}
  }

  Future<void> _persistSchedulesLocally() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final mapToSave = <String, dynamic>{};
      MockData.childSchedules.forEach((key, list) {
        mapToSave[key] = list.map((s) => s.toJson()).toList();
      });
      await prefs.setString(_persistedSchedulesKey, jsonEncode(mapToSave));
    } catch (_) {}
  }

  Future<void> _persistRecordsLocally() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = jsonEncode(MockData.records.map((r) => r.toJson()).toList());
      await prefs.setString(_persistedRecordsKey, data);
    } catch (_) {}
  }

  Future<void> _persistNotificationsLocally() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = jsonEncode(
        MockData.notifications.map((n) => n.toJson()).toList(),
      );
      await prefs.setString(_persistedNotificationsKey, data);
    } catch (_) {}
  }

  Future<void> _persistRequestsLocally() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = jsonEncode(
        MockData.serviceRequests.map((r) => r.toJson()).toList(),
      );
      await prefs.setString(_persistedRequestsKey, data);
    } catch (_) {}
  }

  Future<void> _persistAnnouncementsLocally() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = jsonEncode(
        MockData.announcements.map((a) => a.toJson()).toList(),
      );
      await prefs.setString(_persistedAnnouncementsKey, data);
    } catch (_) {}
  }

  Future<void> _persistAmendmentsLocally() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = jsonEncode(
        MockData.amendments.map((a) => a.toJson()).toList(),
      );
      await prefs.setString(_persistedAmendmentsKey, data);
    } catch (_) {}
  }

  void subscribeToSupabaseRealtimeData() {
    if (!AppConfig.isSupabaseConfigured || _supabaseRealtimeChannel != null) {
      return;
    }
    try {
      final client = Supabase.instance.client;
      _supabaseRealtimeChannel = client.channel('public:db-changes')
        ..onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'children',
          callback: (payload) => notifyDataChanged(DataChangeType.child),
        )
        ..onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'immunization_schedules',
          callback: (payload) => notifyDataChanged(DataChangeType.schedule),
        )
        ..onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'immunization_records',
          callback: (payload) => notifyDataChanged(DataChangeType.record),
        )
        ..onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'notifications',
          callback: (payload) => notifyDataChanged(DataChangeType.notification),
        )
        ..onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'announcements',
          callback: (payload) => notifyDataChanged(DataChangeType.announcement),
        )
        ..onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'service_requests',
          callback: (payload) => notifyDataChanged(DataChangeType.request),
        )
        ..subscribe();
    } catch (_) {}
  }

  Future<List<Municipality>> getMunicipalities() async {
    if (AppConfig.useMockData) return LocationData.municipalities;
    _requireSupabase();
    final data = await Supabase.instance.client.from('municipalities').select();
    return (data as List)
        .map(
          (e) => Municipality(
            id: e['id'] as String,
            name: e['name'] as String,
            province: e['province'] as String,
            targetCoverage: e['target_coverage'] as int? ?? 80,
            currentCoverage: (e['current_coverage'] as num?)?.toDouble() ?? 0,
          ),
        )
        .toList();
  }

  Future<List<Barangay>> getBarangays({String? municipalityId}) async {
    if (AppConfig.useMockData) {
      if (municipalityId == null) return LocationData.barangays;
      return LocationData.barangaysForMunicipality(municipalityId);
    }
    _requireSupabase();
    var query = Supabase.instance.client.from('barangays').select();
    if (municipalityId != null) {
      query = query.eq('municipality_id', municipalityId);
    }
    final data = await query;
    return (data as List).map((e) => Barangay.fromJson(e)).toList();
  }

  Future<List<Purok>> getPuroks({String? barangayId}) async {
    if (AppConfig.useMockData) {
      return MockData.puroks
          .where((p) => barangayId == null || p.barangayId == barangayId)
          .toList();
    }
    _requireSupabase();
    var query = Supabase.instance.client.from('puroks').select();
    if (barangayId != null) query = query.eq('barangay_id', barangayId);
    final data = await query;
    return (data as List).map((e) => Purok.fromJson(e)).toList();
  }

  Future<Purok> addPurok({
    required String barangayId,
    required String name,
  }) async {
    // Puroks are fixed to 7 for Barangay Puyat. Return existing if matched.
    final existing = LocationData.puroksForBarangay(barangayId)
        .where((p) => p.name.toLowerCase() == name.trim().toLowerCase())
        .firstOrNull;
    if (existing != null) return existing;
    // Fallback: return first purok of the barangay.
    return LocationData.puroksForBarangay(barangayId).first;
  }

  Future<bool> deductPurok(String purokId) async {
    // Puroks are fixed — deduction is not allowed.
    return false;
  }

  Future<List<Vaccine>> getVaccines() async {
    if (AppConfig.useMockData) return MockData.vaccines;
    _requireSupabase();
    final data = await Supabase.instance.client
        .from('vaccines')
        .select()
        .eq('is_active', true);
    return (data as List).map((e) => Vaccine.fromJson(e)).toList();
  }

  Future<List<Child>> getChildren({
    String? parentId,
    String? barangayId,
    VaccineStatus? status,
  }) async {
    if (AppConfig.useMockData) {
      if (!_hasLoadedPersistedData) await loadPersistedData();
      // Statuses depend on today's date, so refresh each child's overall
      // status from its doses rather than trusting the stored value.
      for (var i = 0; i < MockData.children.length; i++) {
        final c = MockData.children[i];
        final overall = ImmunizationScheduleService.computeChildOverallStatus(
          await getSchedules(c.id),
        );
        if (overall != c.overallStatus) {
          MockData.children[i] = c.copyWith(overallStatus: overall);
        }
      }
      var list = MockData.children.toList();
      if (parentId != null) {
        list = list.where((c) => c.parentId == parentId).toList();
      }
      if (barangayId != null) {
        list = list.where((c) => c.barangayId == barangayId).toList();
      }
      if (status != null) {
        list = list.where((c) => c.overallStatus == status).toList();
      }
      return list;
    }
    _requireSupabase();
    var query = Supabase.instance.client.from('children').select();
    if (parentId != null) query = query.eq('parent_id', parentId);
    if (barangayId != null) query = query.eq('barangay_id', barangayId);
    final data = await query;
    return (data as List).map((e) => Child.fromJson(e)).toList();
  }

  Future<Child?> getChild(String id) async {
    final children = await getChildren();
    try {
      return children.firstWhere((c) => c.id == id);
    } catch (_) {
      return null;
    }
  }

  Future<List<Child>> searchChildren({
    String? query,
    String? barangayId,
    String? purokId,
    VaccineStatus? status,
  }) async {
    var list = await getChildren(barangayId: barangayId, status: status);
    if (purokId != null) {
      list = list.where((c) => c.purokId == purokId).toList();
    }
    if (query != null && query.isNotEmpty) {
      final q = query.toLowerCase();
      list = list.where((c) => c.fullName.toLowerCase().contains(q)).toList();
    }
    return list;
  }

  /// BHW only: creates the child profile and initializes the child's
  /// immunization record (one row per required vaccine dose).
  Future<Child> registerChild({
    required Child child,
    required List<Vaccine> vaccines,
    required AppUser actor,
  }) async {
    ImmunizationPermissions.ensure(actor, ImmunizationAction.createChild);
    ImmunizationPermissions.ensure(
      actor,
      ImmunizationAction.createInitialRecord,
    );
    if (child.dateOfBirth.isAfter(DateTime.now())) {
      throw const VaccinationValidationException(
        'Date of birth cannot be in the future.',
      );
    }
    final schedules = ImmunizationScheduleService.generateSchedules(
      childId: child.id,
      dateOfBirth: child.dateOfBirth,
      vaccines: vaccines,
    );
    if (schedules.isEmpty) {
      throw const VaccinationValidationException(
        'No active vaccines are available. Child registration cannot continue.',
      );
    }
    final overall = ImmunizationScheduleService.computeChildOverallStatus(
      schedules,
    );
    final updatedChild = child.copyWith(overallStatus: overall);

    if (AppConfig.useMockData) {
      MockData.children.add(updatedChild);
      MockData.childSchedules[child.id] = schedules;
      await _persistChildrenLocally();
      await _persistSchedulesLocally();
      notifyDataChanged(DataChangeType.child, updatedChild.id);
      return updatedChild;
    }

    _requireSupabase();
    await Supabase.instance.client.rpc(
      'register_child_with_schedules',
      params: {
        'p_child': updatedChild.toDbJson(),
        'p_schedules': schedules.map((s) => s.toDbJson()).toList(),
      },
    );
    notifyDataChanged(DataChangeType.child, updatedChild.id);
    return updatedChild;
  }

  /// BHW only: updates the child's demographic and household information.
  Future<Child> updateChild(Child child, {required AppUser actor}) async {
    ImmunizationPermissions.ensure(actor, ImmunizationAction.updateChild);
    if (AppConfig.useMockData) {
      final index = MockData.children.indexWhere((c) => c.id == child.id);
      if (index != -1) {
        MockData.children[index] = child;
      }
      await _persistChildrenLocally();
      notifyDataChanged(DataChangeType.child, child.id);
      return child;
    }
    _requireSupabase();
    await Supabase.instance.client
        .from('children')
        .update(child.toDbJson())
        .eq('id', child.id);
    notifyDataChanged(DataChangeType.child, child.id);
    return child;
  }

  // Child profiles are never deleted (permission matrix: "Delete child
  // profile: No" for every role), so there is no deleteChild operation.

  Future<List<ImmunizationSchedule>> getSchedules(String childId) async {
    if (AppConfig.useMockData) {
      if (!_hasLoadedPersistedData) await loadPersistedData();
      final list = await _backfillMissingDoses(
        childId,
        MockData.schedulesForChild(childId),
      );
      return ImmunizationScheduleService.recalculateSchedulesWithIntervals(
        list,
      );
    }
    _requireSupabase();
    final data = await Supabase.instance.client
        .from('immunization_schedules')
        .select('*, vaccines(vaccine_name, recommended_age, dose_number)')
        .eq('child_id', childId)
        .order('scheduled_date');
    final raw = (data as List).map((e) {
      final vaccine = e['vaccines'] as Map<String, dynamic>?;
      final name = vaccine?['vaccine_name'] as String?;
      final dose = vaccine?['dose_number'] as int? ?? 1;
      return ImmunizationSchedule.fromJson({
        ...e,
        // Same label as the catalog's displayName, e.g. "Pentavalent (Dose 2)".
        'vaccine_name': name == null || dose <= 1 ? name : '$name (Dose $dose)',
        'recommended_age': vaccine?['recommended_age'],
      });
    }).toList();
    return ImmunizationScheduleService.recalculateSchedulesWithIntervals(raw);
  }

  /// Adds any dose the configured program requires but the child's stored
  /// record is missing. This covers records created before the program
  /// changed, for example IPV dose 2 and MMR dose 2.
  Future<List<ImmunizationSchedule>> _backfillMissingDoses(
    String childId,
    List<ImmunizationSchedule> existing,
  ) async {
    final child = MockData.children.where((c) => c.id == childId).firstOrNull;
    if (child == null) return existing;
    final present = existing.map((s) => s.vaccineId).toSet();
    final missing = MockData.vaccines
        .where((v) => v.isActive && !present.contains(v.id))
        .toList();
    if (missing.isEmpty) return existing;
    final added = ImmunizationScheduleService.generateSchedules(
      childId: childId,
      dateOfBirth: child.dateOfBirth,
      vaccines: missing,
    );
    final merged = [...existing, ...added];
    MockData.childSchedules[childId] = merged;
    await _persistSchedulesLocally();
    return merged;
  }

  Future<void> _saveSchedule(ImmunizationSchedule schedule) async {
    if (AppConfig.useMockData) {
      final list =
          MockData.childSchedules[schedule.childId] ??
          MockData.schedulesForChild(schedule.childId);
      final idx = list.indexWhere((s) => s.id == schedule.id);
      if (idx != -1) {
        list[idx] = schedule;
        final recalculated =
            ImmunizationScheduleService.recalculateSchedulesWithIntervals(list);
        MockData.childSchedules[schedule.childId] = recalculated;
        _updateMockChildOverallStatus(schedule.childId, recalculated);
        await _persistSchedulesLocally();
        await _persistChildrenLocally();
      }
      notifyDataChanged(DataChangeType.schedule, schedule.childId);
      return;
    }
    _requireSupabase();
    await Supabase.instance.client
        .from('immunization_schedules')
        .update(schedule.toDbJson())
        .eq('id', schedule.id);
    notifyDataChanged(DataChangeType.schedule, schedule.childId);
  }

  /// Nurse only: moves a pending dose to a new return date ("petsa ng
  /// pagbalik").
  Future<void> rescheduleDose({
    required ImmunizationSchedule schedule,
    required DateTime newDate,
    required AppUser actor,
  }) async {
    ImmunizationPermissions.ensure(
      actor,
      ImmunizationAction.recordAdministration,
    );
    if (schedule.status == VaccineStatus.completed) {
      throw const VaccinationValidationException(
        'A dose that has already been given cannot be rescheduled.',
      );
    }
    await _saveSchedule(
      schedule.copyWith(
        scheduledDate: newDate,
        status: ImmunizationScheduleService.computeStatus(
          newDate,
          DateTime.now(),
        ),
      ),
    );
  }

  void _updateMockChildOverallStatus(
    String childId,
    List<ImmunizationSchedule> schedules,
  ) {
    final overall = ImmunizationScheduleService.computeChildOverallStatus(
      schedules,
    );
    final childIndex = MockData.children.indexWhere((c) => c.id == childId);
    if (childIndex != -1) {
      MockData.children[childIndex] = MockData.children[childIndex].copyWith(
        overallStatus: overall,
      );
    }
  }

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Shared date rule: a vaccination date must be on or after the child's
  /// birth date and no later than today.
  static void validateVaccinationDate(DateTime? dateGiven, Child child) {
    if (dateGiven == null) {
      throw const VaccinationValidationException(
        'Enter the actual date the vaccine was administered.',
      );
    }
    final given = _dateOnly(dateGiven);
    if (given.isAfter(_dateOnly(DateTime.now()))) {
      throw const VaccinationValidationException(
        'The vaccination date cannot be in the future.',
      );
    }
    if (given.isBefore(_dateOnly(child.dateOfBirth))) {
      throw const VaccinationValidationException(
        "The vaccination date cannot be before the child's date of birth.",
      );
    }
  }

  /// Active (non-voided) administration entries for one child and dose.
  Future<List<ImmunizationRecord>> _activeRecords(
    String childId,
    String vaccineId,
  ) async {
    if (AppConfig.useMockData) {
      return MockData.records
          .where(
            (r) =>
                r.childId == childId && r.vaccineId == vaccineId && !r.isVoided,
          )
          .toList();
    }
    _requireSupabase();
    final data = await Supabase.instance.client
        .from('immunization_records')
        .select()
        .match({'child_id': childId, 'vaccine_id': vaccineId})
        .isFilter('voided_at', null);
    return (data as List)
        .map((e) => ImmunizationRecord.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Vaccine catalog entry for a dose, plus the entry for the dose before it
  /// in the same series (null for dose 1).
  Future<({Vaccine? vaccine, Vaccine? previous})> _doseContext(
    String vaccineId,
  ) async {
    final catalog = await getVaccines();
    final vaccine = catalog.where((v) => v.id == vaccineId).firstOrNull;
    if (vaccine == null || vaccine.doseNumber <= 1) {
      return (vaccine: vaccine, previous: null);
    }
    final previous = catalog
        .where(
          (v) =>
              v.vaccineName == vaccine.vaccineName &&
              v.doseNumber == vaccine.doseNumber - 1,
        )
        .firstOrNull;
    return (vaccine: vaccine, previous: previous);
  }

  /// Nurse only: records the actual administration of one vaccine dose
  /// against an existing child profile and immunization record.
  ///
  /// Validates the vaccine, dose number and date, and blocks duplicate
  /// entries for the same dose.
  Future<ImmunizationRecord> recordVaccination({
    required ImmunizationRecord record,
    required ImmunizationSchedule schedule,
    required AppUser actor,
  }) async {
    ImmunizationPermissions.ensure(
      actor,
      ImmunizationAction.recordAdministration,
    );

    final child = await getChild(record.childId);
    if (child == null) {
      throw const VaccinationValidationException('Child record not found.');
    }
    validateVaccinationDate(record.dateGiven, child);

    final schedules = await getSchedules(child.id);
    final current = schedules.where((s) => s.id == schedule.id).firstOrNull;
    if (current == null) {
      throw const VaccinationValidationException(
        "This dose is not part of the child's immunization record.",
      );
    }
    if (current.vaccineId != record.vaccineId) {
      throw const VaccinationValidationException(
        'The selected vaccine does not match the selected dose.',
      );
    }
    final doseLabel = current.vaccineName ?? 'This dose';
    if (current.status == VaccineStatus.completed ||
        (await _activeRecords(child.id, record.vaccineId)).isNotEmpty) {
      throw VaccinationValidationException(
        '$doseLabel is already recorded for ${child.fullName}. '
        'Use a correction to change it.',
      );
    }

    final ctx = await _doseContext(record.vaccineId);
    if (ctx.previous != null) {
      final prev = schedules
          .where((s) => s.vaccineId == ctx.previous!.id)
          .firstOrNull;
      if (prev == null || prev.status != VaccineStatus.completed) {
        throw VaccinationValidationException(
          'Record ${ctx.previous!.displayName} before $doseLabel.',
        );
      }
      if (prev.dateGiven != null &&
          !_dateOnly(record.dateGiven!).isAfter(_dateOnly(prev.dateGiven!))) {
        throw VaccinationValidationException(
          '$doseLabel must be given after ${ctx.previous!.displayName} '
          '(${DateFormat.yMMMd().format(prev.dateGiven!)}).',
        );
      }
    }

    final saved = record.copyWith(
      recordedBy: actor.id,
      status: VaccineStatus.completed,
    );
    final updatedSchedule = current.copyWith(
      status: VaccineStatus.completed,
      dateGiven: saved.dateGiven,
      remarks: saved.remarks,
    );
    if (AppConfig.useMockData) {
      MockData.records.add(saved);
      await _saveSchedule(updatedSchedule);
      await _persistRecordsLocally();
      notifyDataChanged(DataChangeType.record, saved.childId);
      return saved;
    }
    _requireSupabase();
    await Supabase.instance.client
        .from('immunization_records')
        .insert(saved.toDbJson());
    await _saveSchedule(updatedSchedule);
    notifyDataChanged(DataChangeType.record, saved.childId);
    return saved;
  }

  Future<void> _writeAmendment(VaccinationAmendment amendment) async {
    if (AppConfig.useMockData) {
      MockData.amendments.add(amendment);
      await _persistAmendmentsLocally();
      return;
    }
    _requireSupabase();
    await Supabase.instance.client
        .from('vaccination_amendments')
        .insert(amendment.toJson());
  }

  /// Audit trail for one child, newest first.
  Future<List<VaccinationAmendment>> getAmendments(String childId) async {
    if (AppConfig.useMockData) {
      if (!_hasLoadedPersistedData) await loadPersistedData();
      final list = MockData.amendments
          .where((a) => a.childId == childId)
          .toList();
      list.sort((a, b) => b.amendedAt.compareTo(a.amendedAt));
      return list;
    }
    _requireSupabase();
    final data = await Supabase.instance.client
        .from('vaccination_amendments')
        .select()
        .eq('child_id', childId)
        .order('amended_at', ascending: false);
    return (data as List)
        .map((e) => VaccinationAmendment.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  static String _requireReason(String reason) {
    final trimmed = reason.trim();
    if (trimmed.isEmpty) {
      throw const VaccinationValidationException(
        'A reason is required for any change to a vaccination entry.',
      );
    }
    return trimmed;
  }

  /// Nurse only: removes a recorded dose that was entered by mistake.
  ///
  /// Nothing is deleted. The entry is voided, the dose goes back to pending
  /// and the reversal is written to the audit trail.
  Future<void> revertVaccination({
    required String childId,
    required String scheduleId,
    required String reason,
    required AppUser actor,
  }) async {
    ImmunizationPermissions.ensure(actor, ImmunizationAction.amendVaccination);
    final why = _requireReason(reason);
    final schedules = await getSchedules(childId);
    final sched = schedules.firstWhere((s) => s.id == scheduleId);
    if (sched.status != VaccineStatus.completed) {
      throw const VaccinationValidationException(
        'Only a recorded dose can be reversed.',
      );
    }

    // Keep the series consistent: a later dose must be reversed first.
    final catalog = await getVaccines();
    final vaccine = catalog.where((v) => v.id == sched.vaccineId).firstOrNull;
    if (vaccine != null) {
      final laterIds = catalog
          .where(
            (v) =>
                v.vaccineName == vaccine.vaccineName &&
                v.doseNumber > vaccine.doseNumber,
          )
          .map((v) => v.id)
          .toSet();
      final laterGiven = schedules.any(
        (s) =>
            laterIds.contains(s.vaccineId) &&
            s.status == VaccineStatus.completed,
      );
      if (laterGiven) {
        throw VaccinationValidationException(
          'Reverse the later ${vaccine.vaccineName} dose(s) first.',
        );
      }
    }

    final now = DateTime.now();
    final isPast = sched.scheduledDate.isBefore(now);
    await _saveSchedule(
      sched.copyWith(
        status: isPast ? VaccineStatus.overdue : VaccineStatus.upcoming,
        clearDateGiven: true,
        remarks: 'Reversed: $why',
      ),
    );

    if (AppConfig.useMockData) {
      for (var i = 0; i < MockData.records.length; i++) {
        final r = MockData.records[i];
        if (r.childId == childId &&
            r.vaccineId == sched.vaccineId &&
            !r.isVoided) {
          MockData.records[i] = r.copyWith(voidedAt: now, voidReason: why);
        }
      }
      await _persistRecordsLocally();
    } else {
      await Supabase.instance.client
          .from('immunization_records')
          .update({'voided_at': now.toIso8601String(), 'void_reason': why})
          .match({'child_id': childId, 'vaccine_id': sched.vaccineId})
          .isFilter('voided_at', null);
    }

    await _writeAmendment(
      VaccinationAmendment(
        id: generateId(),
        childId: childId,
        scheduleId: sched.id,
        vaccineId: sched.vaccineId,
        vaccineName: sched.vaccineName,
        action: AmendmentAction.reversal,
        previousDateGiven: sched.dateGiven,
        previousRemarks: sched.remarks,
        reason: why,
        amendedBy: actor.id,
        amendedByName: actor.fullName,
        amendedAt: now,
      ),
    );
    notifyDataChanged(DataChangeType.record, childId);
  }

  /// Nurse only: corrects the date or remarks of a recorded dose. The
  /// before and after values are kept in the audit trail.
  Future<void> updateVaccinationRecord({
    required String childId,
    required String scheduleId,
    required DateTime dateGiven,
    String? remarks,
    required String reason,
    required AppUser actor,
  }) async {
    ImmunizationPermissions.ensure(actor, ImmunizationAction.amendVaccination);
    final why = _requireReason(reason);
    final child = await getChild(childId);
    if (child == null) {
      throw const VaccinationValidationException('Child record not found.');
    }
    validateVaccinationDate(dateGiven, child);

    final schedules = await getSchedules(childId);
    final sched = schedules.firstWhere((s) => s.id == scheduleId);
    if (sched.status != VaccineStatus.completed) {
      throw const VaccinationValidationException(
        'Only a recorded dose can be corrected.',
      );
    }
    final ctx = await _doseContext(sched.vaccineId);
    if (ctx.previous != null) {
      final prev = schedules
          .where((s) => s.vaccineId == ctx.previous!.id)
          .firstOrNull;
      if (prev?.dateGiven != null &&
          !_dateOnly(dateGiven).isAfter(_dateOnly(prev!.dateGiven!))) {
        throw VaccinationValidationException(
          '${sched.vaccineName} must be dated after '
          '${ctx.previous!.displayName} '
          '(${DateFormat.yMMMd().format(prev.dateGiven!)}).',
        );
      }
    }

    final newRemarks = remarks ?? sched.remarks;
    await _saveSchedule(
      sched.copyWith(
        status: VaccineStatus.completed,
        dateGiven: dateGiven,
        remarks: newRemarks,
      ),
    );
    if (AppConfig.useMockData) {
      final recIdx = MockData.records.indexWhere(
        (r) =>
            r.childId == childId &&
            r.vaccineId == sched.vaccineId &&
            !r.isVoided,
      );
      if (recIdx != -1) {
        MockData.records[recIdx] = MockData.records[recIdx].copyWith(
          dateGiven: dateGiven,
          remarks: newRemarks,
        );
        await _persistRecordsLocally();
      }
    } else {
      await Supabase.instance.client
          .from('immunization_records')
          .update({
            'date_given': dateGiven.toIso8601String().split('T').first,
            'remarks': newRemarks,
          })
          .match({'child_id': childId, 'vaccine_id': sched.vaccineId})
          .isFilter('voided_at', null);
    }

    await _writeAmendment(
      VaccinationAmendment(
        id: generateId(),
        childId: childId,
        scheduleId: sched.id,
        vaccineId: sched.vaccineId,
        vaccineName: sched.vaccineName,
        action: AmendmentAction.correction,
        previousDateGiven: sched.dateGiven,
        newDateGiven: dateGiven,
        previousRemarks: sched.remarks,
        newRemarks: newRemarks,
        reason: why,
        amendedBy: actor.id,
        amendedByName: actor.fullName,
        amendedAt: DateTime.now(),
      ),
    );
    notifyDataChanged(DataChangeType.record, childId);
  }

  Future<void> markDefaulterFollowUpDone({
    required String childId,
    required String scheduleId,
    String? notes,
  }) async {
    final schedules = await getSchedules(childId);
    final sched = schedules.firstWhere((s) => s.id == scheduleId);
    final followUpNote = notes != null && notes.isNotEmpty
        ? 'Follow-up done: $notes'
        : 'Follow-up completed on ${DateFormat('yyyy-MM-dd').format(DateTime.now())}';
    final updated = sched.copyWith(remarks: followUpNote);
    await _saveSchedule(updated);
    notifyDataChanged(DataChangeType.schedule, childId);
  }

  Future<List<AppNotification>> getNotifications(String userId) async {
    if (AppConfig.useMockData) {
      if (!_hasLoadedPersistedData) await loadPersistedData();
      return MockData.notifications.where((n) => n.userId == userId).toList();
    }
    _requireSupabase();
    final data = await Supabase.instance.client
        .from('notifications')
        .select()
        .eq('user_id', userId)
        .order('created_at', ascending: false);
    return (data as List).map((e) => AppNotification.fromJson(e)).toList();
  }

  Future<void> markNotificationRead(String id) async {
    if (AppConfig.useMockData) {
      final index = MockData.notifications.indexWhere((n) => n.id == id);
      if (index != -1) {
        final n = MockData.notifications[index];
        MockData.notifications[index] = n.copyWith(isRead: true);
        await _persistNotificationsLocally();
      }
      notifyDataChanged(DataChangeType.notification, id);
      return;
    }
    _requireSupabase();
    await Supabase.instance.client
        .from('notifications')
        .update({'status': 'read'})
        .eq('id', id);
    notifyDataChanged(DataChangeType.notification, id);
  }

  Future<void> markAllNotificationsRead(String userId) async {
    if (AppConfig.useMockData) {
      var changed = false;
      for (var index = 0; index < MockData.notifications.length; index++) {
        final notification = MockData.notifications[index];
        if (notification.userId == userId && !notification.isRead) {
          MockData.notifications[index] = notification.copyWith(isRead: true);
          changed = true;
        }
      }
      if (changed) await _persistNotificationsLocally();
    } else {
      _requireSupabase();
      await Supabase.instance.client
          .from('notifications')
          .update({'status': 'read'})
          .eq('user_id', userId)
          .neq('status', 'read');
    }
    notifyDataChanged(DataChangeType.notification, userId);
  }

  Future<AppNotification> sendBhwNotification({
    required String childId,
    required String title,
    required String message,
    NotificationType type = NotificationType.overdue,
  }) async {
    if (AppConfig.useMockData) {
      final child = await getChild(childId);
      if (child?.parentId == null || child!.parentId!.isEmpty) {
        throw StateError('Child has no linked parent account.');
      }
      return createNotification(
        userId: child.parentId!,
        childId: childId,
        title: title,
        message: message,
        type: type,
      );
    }

    _requireSupabase();
    final rpcResult = await Supabase.instance.client.rpc(
      'send_bhw_notification',
      params: {
        'p_child_id': childId,
        'p_title': title,
        'p_message': message,
        'p_type': type.name,
      },
    );
    final notificationId = rpcResult is String
        ? rpcResult
        : rpcResult.toString().replaceAll('"', '');

    final child = await getChild(childId);
    final notification = AppNotification(
      id: notificationId,
      userId: child?.parentId ?? '',
      childId: childId,
      title: title,
      message: message,
      type: type,
      isRead: false,
      sentAt: DateTime.now(),
      createdAt: DateTime.now(),
    );
    NotificationService.dispatchPushNotification(notification);
    notifyDataChanged(DataChangeType.notification, notification.id);
    return notification;
  }

  Future<AppNotification> createNotification({
    required String userId,
    required String title,
    required String message,
    NotificationType type = NotificationType.reminder,
    String? childId,
  }) async {
    final notif = AppNotification(
      id: generateId(),
      userId: userId,
      childId: childId,
      title: title,
      message: message,
      type: type,
      isRead: false,
      sentAt: DateTime.now(),
      createdAt: DateTime.now(),
    );

    if (AppConfig.useMockData) {
      MockData.notifications.insert(0, notif);
      await _persistNotificationsLocally();
    } else {
      _requireSupabase();
      await Supabase.instance.client
          .from('notifications')
          .insert(notif.toJson());
    }

    // Instantly dispatch via real-time push stream
    NotificationService.dispatchPushNotification(notif);
    notifyDataChanged(DataChangeType.notification, notif.id);

    return notif;
  }

  Future<List<AppUser>> getParentDirectory() async {
    if (AppConfig.useMockData) {
      return MockData.users
          .where(
            (user) =>
                user.role == UserRole.parent &&
                user.status == AccountStatus.active,
          )
          .toList();
    }

    _requireSupabase();
    final data = await Supabase.instance.client
        .from('parent_directory')
        .select('user_id,full_name,contact_number');
    return (data as List).map((entry) {
      final parent = Map<String, dynamic>.from(entry as Map);
      return AppUser.fromJson({
        'id': parent['user_id'],
        'full_name': parent['full_name'],
        'contact_number': parent['contact_number'],
        'role': UserRole.parent.value,
        'status': AccountStatus.active.name,
      });
    }).toList();
  }

  Future<List<AppUser>> getUsers({UserRole? role}) async {
    if (AppConfig.useMockData) {
      if (role == null) return MockData.users;
      return MockData.users.where((u) => u.role == role).toList();
    }
    _requireSupabase();
    var query = Supabase.instance.client.from('users').select();
    if (role != null) query = query.eq('role', role.value);
    final data = await query;
    return (data as List).map((e) => AppUser.fromJson(e)).toList();
  }

  Future<AppUser> updateUser(AppUser user) async {
    if (AppConfig.useMockData) {
      final index = MockData.users.indexWhere((u) => u.id == user.id);
      if (index != -1) {
        MockData.users[index] = user;
      }
      return user;
    }
    _requireSupabase();
    await Supabase.instance.client
        .from('users')
        .update({
          'full_name': user.fullName,
          'contact_number': user.contactNumber,
          'email': user.email,
          'username': user.username,
          'barangay_id': user.barangayId,
          'purok_id': user.purokId,
          'status': user.status.name,
        })
        .eq('id', user.id);
    return user;
  }

  Future<void> deleteUser(String userId) async {
    if (AppConfig.useMockData) {
      MockData.users.removeWhere((u) => u.id == userId);
      return;
    }
    _requireSupabase();
    await Supabase.instance.client.from('users').delete().eq('id', userId);
  }

  Future<List<DefaulterEntry>> getDefaulters({String? barangayId}) async {
    final children = await getChildren(barangayId: barangayId);
    final defaulters = <DefaulterEntry>[];
    for (final child in children) {
      final schedules = await getSchedules(child.id);
      for (final schedule in schedules.where(
        (s) => s.status == VaccineStatus.overdue,
      )) {
        final days = DateTime.now().difference(schedule.scheduledDate).inDays;
        defaulters.add(
          DefaulterEntry(
            child: child,
            missedSchedule: schedule,
            daysOverdue: days,
          ),
        );
      }
    }
    return defaulters;
  }

  Future<CoverageStats> getCoverageStats() async {
    if (AppConfig.useMockData) return MockData.coverageStats;
    _requireSupabase();
    final children = await getChildren();
    final allSchedules = <ImmunizationSchedule>[];
    for (final child in children) {
      allSchedules.addAll(await getSchedules(child.id));
    }
    return ImmunizationScheduleService.computeCoverageStats(
      allSchedules,
      children.length,
    );
  }

  Future<List<MunicipalCoverage>> getMunicipalCoverage() async {
    if (AppConfig.useMockData) return LocationData.municipalCoverageList;
    _requireSupabase();
    final municipalities = await getMunicipalities();
    final municipality =
        municipalities
            .where((m) => m.id == LocationData.defaultMunicipalityId)
            .firstOrNull ??
        LocationData.defaultMunicipality;
    final brgys = await getBarangays(municipalityId: municipality.id);
    final stats = await getCoverageStats();

    return [
      MunicipalCoverage(
        municipality: municipality,
        totalChildren: stats.totalChildren,
        totalBarangays: brgys.length,
        coveragePercent: stats.coveragePercent,
        due: stats.due,
        overdue: stats.overdue,
        barangays: brgys,
      ),
    ];
  }

  Future<List<RoadmapMilestone>> getMunicipalRoadmap(
    String municipalityId,
  ) async {
    if (AppConfig.useMockData) {
      return LocationData.roadmapForMunicipality(municipalityId);
    }
    _requireSupabase();
    throw UnsupportedError(
      'Municipal roadmaps are not enabled on this Supabase backend yet.',
    );
  }

  // ===========================================================================
  // SERVICE REQUESTS OPERATIONS
  // ===========================================================================

  Future<List<ServiceRequest>> getServiceRequests({
    String? residentId,
    RequestStatus? status,
  }) async {
    if (AppConfig.useMockData) {
      if (!_hasLoadedPersistedData) await loadPersistedData();
      var list = MockData.serviceRequests.toList();
      if (residentId != null) {
        list = list.where((r) => r.residentId == residentId).toList();
      }
      if (status != null) {
        list = list.where((r) => r.status == status).toList();
      }
      list.sort((a, b) => b.submissionDate.compareTo(a.submissionDate));
      return list;
    }
    _requireSupabase();
    var query = Supabase.instance.client.from('service_requests').select();
    if (residentId != null) {
      query = query.eq('resident_id', residentId);
    }
    if (status != null) {
      query = query.eq('status', status.name);
    }
    final rows = await query.order('submission_date', ascending: false);
    return (rows as List)
        .map(
          (row) =>
              ServiceRequest.fromJson(Map<String, dynamic>.from(row as Map)),
        )
        .toList();
  }

  Future<ServiceRequest> createServiceRequest({
    required String residentId,
    required String residentName,
    String? contactNumber,
    String? purokName,
    String? childId,
    String? childName,
    required ServiceRequestType type,
    required String notes,
  }) async {
    if (!AppConfig.useMockData) {
      _requireSupabase();
      final row = await Supabase.instance.client
          .from('service_requests')
          .insert({
            'resident_id': residentId,
            'resident_name': residentName,
            'contact_number': contactNumber,
            'purok_name': purokName,
            'child_id': childId,
            'child_name': childName,
            'type': type.name,
            'notes': notes,
            'status': RequestStatus.submitted.name,
          })
          .select()
          .single();
      final request = ServiceRequest.fromJson(
        Map<String, dynamic>.from(row as Map),
      );
      try {
        await createNotification(
          userId: residentId,
          title: 'Service Request Submitted (${request.referenceNumber})',
          message:
              'Your ${type.label} request has been submitted to Barangay Puyat Health Station. Tracking status is now Active.',
          type: NotificationType.system,
          childId: childId,
        );
      } catch (_) {}
      notifyDataChanged(DataChangeType.request, request.id);
      return request;
    }
    final now = DateTime.now();
    final count = MockData.serviceRequests.length + 1;
    final referenceNumber =
        'PC-PUYAT-${now.year}-${count.toString().padLeft(4, '0')}';

    final request = ServiceRequest(
      id: generateId(),
      referenceNumber: referenceNumber,
      residentId: residentId,
      residentName: residentName,
      contactNumber: contactNumber,
      purokName: purokName,
      childId: childId,
      childName: childName,
      type: type,
      notes: notes,
      status: RequestStatus.submitted,
      submissionDate: now,
      lastUpdate: now,
    );

    MockData.serviceRequests.insert(0, request);
    await _persistRequestsLocally();

    // Notify resident of successful submission
    await createNotification(
      userId: residentId,
      title: 'Service Request Submitted ($referenceNumber)',
      message:
          'Your ${type.label} request has been submitted to Barangay Puyat Health Station. Tracking status is now Active.',
      type: NotificationType.system,
      childId: childId,
    );

    notifyDataChanged(DataChangeType.request, request.id);
    return request;
  }

  Future<ServiceRequest> updateServiceRequestStatus({
    required String requestId,
    required RequestStatus newStatus,
    String? staffNotes,
    String? rejectionReason,
    String? assignedStaffName,
  }) async {
    if (!AppConfig.useMockData) {
      _requireSupabase();
      final payload = <String, dynamic>{
        'status': newStatus.name,
        'last_update': DateTime.now().toUtc().toIso8601String(),
        'staff_notes': ?staffNotes,
        'rejection_reason': ?rejectionReason,
        'assigned_staff_name': ?assignedStaffName,
      };
      final row = await Supabase.instance.client
          .from('service_requests')
          .update(payload)
          .eq('id', requestId)
          .select()
          .single();
      final updated = ServiceRequest.fromJson(
        Map<String, dynamic>.from(row as Map),
      );
      final notifTitle = newStatus == RequestStatus.ready
          ? 'Request Ready for Pickup / Visit!'
          : (newStatus == RequestStatus.completed
                ? 'Request Completed'
                : (newStatus == RequestStatus.rejected
                      ? 'Request Update: Attention Needed'
                      : 'Request Status Updated'));
      final notifMessage = newStatus == RequestStatus.ready
          ? 'Your request ${updated.referenceNumber} (${updated.type.label}) is now READY. Please visit the Barangay Puyat Health Station.'
          : (newStatus == RequestStatus.rejected
                ? 'Your request ${updated.referenceNumber} requires attention: ${rejectionReason ?? "Please contact your Purok BHW."}'
                : 'Your request ${updated.referenceNumber} is now ${newStatus.label}.');
      try {
        await createNotification(
          userId: updated.residentId,
          title: notifTitle,
          message: notifMessage,
          type: newStatus == RequestStatus.rejected
              ? NotificationType.overdue
              : NotificationType.update,
          childId: updated.childId,
        );
      } catch (_) {}
      notifyDataChanged(DataChangeType.request, updated.id);
      return updated;
    }
    final index = MockData.serviceRequests.indexWhere((r) => r.id == requestId);
    if (index == -1) throw Exception('Request not found');

    final old = MockData.serviceRequests[index];
    final updated = old.copyWith(
      status: newStatus,
      staffNotes: staffNotes ?? old.staffNotes,
      rejectionReason: rejectionReason ?? old.rejectionReason,
      assignedStaffName: assignedStaffName ?? old.assignedStaffName,
      lastUpdate: DateTime.now(),
    );

    MockData.serviceRequests[index] = updated;
    await _persistRequestsLocally();

    // Trigger instant notification to resident
    final notifTitle = newStatus == RequestStatus.ready
        ? 'Request Ready for Pickup / Visit!'
        : (newStatus == RequestStatus.completed
              ? 'Request Completed'
              : (newStatus == RequestStatus.rejected
                    ? 'Request Update: Attention Needed'
                    : 'Request Status Updated'));

    final notifMessage = newStatus == RequestStatus.ready
        ? 'Your request ${old.referenceNumber} (${old.type.label}) is now READY. Please visit the Barangay Puyat Health Station.'
        : (newStatus == RequestStatus.rejected
              ? 'Your request ${old.referenceNumber} requires attention: ${rejectionReason ?? "Please contact your Purok BHW."}'
              : 'Your request ${old.referenceNumber} is now ${newStatus.label}.');

    await createNotification(
      userId: old.residentId,
      title: notifTitle,
      message: notifMessage,
      type: newStatus == RequestStatus.rejected
          ? NotificationType.overdue
          : NotificationType.update,
      childId: old.childId,
    );

    notifyDataChanged(DataChangeType.request, updated.id);
    return updated;
  }

  // ===========================================================================
  // BARANGAY ANNOUNCEMENTS OPERATIONS
  // ===========================================================================

  Future<List<BarangayAnnouncement>> getAnnouncements({
    bool publishedOnly = true,
  }) async {
    if (AppConfig.useMockData) {
      if (!_hasLoadedPersistedData) await loadPersistedData();
      var list = MockData.announcements.toList();
      if (publishedOnly) {
        list = list.where((a) => a.isPublished).toList();
      }
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    }
    _requireSupabase();
    final query = publishedOnly
        ? Supabase.instance.client
              .from('announcements')
              .select()
              .eq('is_published', true)
              .order('created_at', ascending: false)
        : Supabase.instance.client
              .from('announcements')
              .select()
              .order('created_at', ascending: false);
    final rows = await query;
    return rows
        .map(
          (row) => BarangayAnnouncement.fromJson(
            Map<String, dynamic>.from(row as Map),
          ),
        )
        .toList();
  }

  Future<BarangayAnnouncement> createAnnouncement({
    required String title,
    required String content,
    required String category,
    AnnouncementPriority priority = AnnouncementPriority.normal,
    required String authorName,
    bool isPublished = true,
  }) async {
    if (!AppConfig.useMockData) {
      _requireSupabase();
      final row = await Supabase.instance.client
          .from('announcements')
          .insert({
            'title': title,
            'content': content,
            'category': category,
            'priority': priority.name,
            'author_name': authorName,
            'is_published': isPublished,
          })
          .select()
          .single();
      final announcement = BarangayAnnouncement.fromJson(
        Map<String, dynamic>.from(row as Map),
      );
      notifyDataChanged(DataChangeType.announcement, announcement.id);
      return announcement;
    }
    final announcement = BarangayAnnouncement(
      id: generateId(),
      title: title,
      content: content,
      category: category,
      priority: priority,
      authorName: authorName,
      isPublished: isPublished,
      createdAt: DateTime.now(),
    );

    MockData.announcements.insert(0, announcement);
    await _persistAnnouncementsLocally();

    // If published, trigger real-time push notification alert
    if (isPublished) {
      final notif = AppNotification(
        id: generateId(),
        userId: 'all',
        title: priority == AnnouncementPriority.urgent
            ? '🚨 URGENT: $title'
            : '📢 Barangay Puyat Announcement',
        message: content,
        type: priority == AnnouncementPriority.urgent
            ? NotificationType.due
            : NotificationType.reminder,
        createdAt: DateTime.now(),
      );
      NotificationService.dispatchPushNotification(notif);
    }

    notifyDataChanged(DataChangeType.announcement, announcement.id);
    return announcement;
  }

  Future<BarangayAnnouncement> updateAnnouncement(
    BarangayAnnouncement announcement,
  ) async {
    if (!AppConfig.useMockData) {
      _requireSupabase();
      final row = await Supabase.instance.client
          .from('announcements')
          .update({
            'title': announcement.title,
            'content': announcement.content,
            'category': announcement.category,
            'priority': announcement.priority.name,
            'author_name': announcement.authorName,
            'is_published': announcement.isPublished,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', announcement.id)
          .select()
          .single();
      final updated = BarangayAnnouncement.fromJson(
        Map<String, dynamic>.from(row as Map),
      );
      notifyDataChanged(DataChangeType.announcement, updated.id);
      return updated;
    }
    final index = MockData.announcements.indexWhere(
      (a) => a.id == announcement.id,
    );
    if (index != -1) {
      final updated = announcement.copyWith(updatedAt: DateTime.now());
      MockData.announcements[index] = updated;
      await _persistAnnouncementsLocally();
      notifyDataChanged(DataChangeType.announcement, updated.id);
      return updated;
    }
    return announcement;
  }

  Future<void> deleteAnnouncement(String id) async {
    if (!AppConfig.useMockData) {
      _requireSupabase();
      await Supabase.instance.client
          .from('announcements')
          .delete()
          .eq('id', id);
      notifyDataChanged(DataChangeType.announcement, id);
      return;
    }
    MockData.announcements.removeWhere((a) => a.id == id);
    await _persistAnnouncementsLocally();
    notifyDataChanged(DataChangeType.announcement, id);
  }

  String generateId() => _uuid.v4();
}
