import 'dart:async';
import 'dart:convert';

import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../config/app_config.dart';
import '../config/constants.dart';
import '../data/locations/location_data.dart';
import '../data/mock/mock_data.dart';
import '../models/models.dart';
import 'immunization_schedule_service.dart';
import 'notification_service.dart';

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

class AuthService {
  final _uuid = const Uuid();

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
    try {
      final prefs = await _prefs.timeout(
        const Duration(seconds: 2),
        onTimeout: () => SharedPreferences.getInstance(),
      );
      final json = prefs.getString(AppConstants.currentUserKey);
      if (json == null) return null;
      return AppUser.fromJson(jsonDecode(json) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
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
    if (AppConfig.useMockData || !AppConfig.isSupabaseConfigured) {
      try {
        await Future.delayed(const Duration(milliseconds: 300));
        final q = emailOrUsername.toLowerCase().trim();
        final user = MockData.users.firstWhere(
          (u) =>
              (u.email?.toLowerCase() == q) ||
              (u.username?.toLowerCase() == q) ||
              (u.role == UserRole.admin &&
                  (q == 'admin' || q.contains('admin'))) ||
              (u.role == UserRole.bhw &&
                  (q == 'bhw' || q == 'ana' || q.contains('bhw'))) ||
              (u.role == UserRole.parent &&
                  (q == 'parent' || q == 'maria' || q.contains('parent'))),
        );
        if (password != MockData.demoPassword) {
          throw Exception('Invalid email/username or password');
        }
        await _saveUser(user);
        return user;
      } catch (_) {
        throw Exception('Invalid email/username or password');
      }
    }

    final response = await Supabase.instance.client.auth.signInWithPassword(
      email: emailOrUsername.contains('@')
          ? emailOrUsername
          : '$emailOrUsername@paketcare.local',
      password: password,
    );
    final profile = await Supabase.instance.client
        .from('users')
        .select()
        .eq('id', response.user!.id)
        .single();
    final user = AppUser.fromJson(profile);
    await _saveUser(user);
    return user;
  }

  Future<AppUser> register({
    required String fullName,
    required String contactNumber,
    required String emailOrUsername,
    required String password,
    required UserRole role,
    required String barangayId,
    required String purokId,
  }) async {
    if (role == UserRole.admin) {
      throw Exception('Admin accounts cannot be created through registration');
    }

    if (AppConfig.useMockData || !AppConfig.isSupabaseConfigured) {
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
        createdAt: DateTime.now(),
      );
      MockData.users.add(user);
      await _saveUser(user);
      return user;
    }

    final email = emailOrUsername.contains('@')
        ? emailOrUsername
        : '$emailOrUsername@paketcare.local';
    final authResponse = await Supabase.instance.client.auth.signUp(
      email: email,
      password: password,
    );
    final userId = authResponse.user!.id;
    await Supabase.instance.client.from('users').insert({
      'id': userId,
      'full_name': fullName,
      'email': emailOrUsername.contains('@') ? emailOrUsername : null,
      'username': emailOrUsername.contains('@') ? null : emailOrUsername,
      'contact_number': contactNumber,
      'role': role.value,
      'barangay_id': barangayId,
      'purok_id': purokId,
    });
    final profile = await Supabase.instance.client
        .from('users')
        .select()
        .eq('id', userId)
        .single();
    final user = AppUser.fromJson(profile);
    await _saveUser(user);
    return user;
  }

  Future<void> resetPassword(String emailOrContact) async {
    if (AppConfig.useMockData || !AppConfig.isSupabaseConfigured) {
      await Future.delayed(const Duration(milliseconds: 600));
      return;
    }
    await Supabase.instance.client.auth.resetPasswordForEmail(emailOrContact);
  }

  Future<AppUser> updateProfile(AppUser user) async {
    if (AppConfig.useMockData || !AppConfig.isSupabaseConfigured) {
      final index = MockData.users.indexWhere((u) => u.id == user.id);
      if (index != -1) {
        MockData.users[index] = user;
      }
    } else {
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
    final user = await getCurrentUser();
    if (user == null) throw Exception('User not logged in');

    if (AppConfig.useMockData || !AppConfig.isSupabaseConfigured) {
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

  static bool _hasLoadedPersistedData = false;
  static RealtimeChannel? _supabaseRealtimeChannel;

  Future<void> loadPersistedData() async {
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
        ..subscribe();
    } catch (_) {}
  }

  Future<List<Municipality>> getMunicipalities() async {
    if (AppConfig.useMockData) return LocationData.municipalities;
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

  Future<Child> registerChild({
    required Child child,
    required List<Vaccine> vaccines,
  }) async {
    final schedules = ImmunizationScheduleService.generateSchedules(
      childId: child.id,
      dateOfBirth: child.dateOfBirth,
      vaccines: vaccines,
    );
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

    await Supabase.instance.client
        .from('children')
        .insert(updatedChild.toJson());
    for (final schedule in schedules) {
      await Supabase.instance.client
          .from('immunization_schedules')
          .insert(schedule.toJson());
    }
    notifyDataChanged(DataChangeType.child, updatedChild.id);
    return updatedChild;
  }

  Future<Child> updateChild(Child child) async {
    if (AppConfig.useMockData) {
      final index = MockData.children.indexWhere((c) => c.id == child.id);
      if (index != -1) {
        MockData.children[index] = child;
      }
      await _persistChildrenLocally();
      notifyDataChanged(DataChangeType.child, child.id);
      return child;
    }
    await Supabase.instance.client
        .from('children')
        .update(child.toJson())
        .eq('id', child.id);
    notifyDataChanged(DataChangeType.child, child.id);
    return child;
  }

  Future<void> deleteChild(String childId) async {
    if (AppConfig.useMockData) {
      MockData.children.removeWhere((c) => c.id == childId);
      MockData.childSchedules.remove(childId);
      MockData.records.removeWhere((r) => r.childId == childId);
      await _persistChildrenLocally();
      await _persistSchedulesLocally();
      await _persistRecordsLocally();
      notifyDataChanged(DataChangeType.child, childId);
      return;
    }
    await Supabase.instance.client
        .from('immunization_records')
        .delete()
        .eq('child_id', childId);
    await Supabase.instance.client
        .from('immunization_schedules')
        .delete()
        .eq('child_id', childId);
    await Supabase.instance.client.from('children').delete().eq('id', childId);
    notifyDataChanged(DataChangeType.child, childId);
  }

  Future<List<ImmunizationSchedule>> getSchedules(String childId) async {
    if (AppConfig.useMockData) {
      if (!_hasLoadedPersistedData) await loadPersistedData();
      final list = MockData.schedulesForChild(childId);
      return ImmunizationScheduleService.recalculateSchedulesWithIntervals(
        list,
      );
    }
    final data = await Supabase.instance.client
        .from('immunization_schedules')
        .select('*, vaccines(vaccine_name, recommended_age)')
        .eq('child_id', childId)
        .order('scheduled_date');
    final raw = (data as List).map((e) {
      final vaccine = e['vaccines'] as Map<String, dynamic>?;
      return ImmunizationSchedule.fromJson({
        ...e,
        'vaccine_name': vaccine?['vaccine_name'],
        'recommended_age': vaccine?['recommended_age'],
      });
    }).toList();
    return ImmunizationScheduleService.recalculateSchedulesWithIntervals(raw);
  }

  Future<void> updateSchedule(ImmunizationSchedule schedule) async {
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
    await Supabase.instance.client
        .from('immunization_schedules')
        .update(schedule.toJson())
        .eq('id', schedule.id);
    notifyDataChanged(DataChangeType.schedule, schedule.childId);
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

  Future<ImmunizationRecord> recordVaccination({
    required ImmunizationRecord record,
    required ImmunizationSchedule schedule,
  }) async {
    final updatedSchedule = schedule.copyWith(
      status: VaccineStatus.completed,
      dateGiven: record.dateGiven,
    );
    if (AppConfig.useMockData) {
      MockData.records.add(record);
      await updateSchedule(updatedSchedule);
      await _persistRecordsLocally();
      notifyDataChanged(DataChangeType.record, record.childId);
      return record;
    }
    await Supabase.instance.client
        .from('immunization_records')
        .insert(record.toJson());
    await updateSchedule(updatedSchedule);
    notifyDataChanged(DataChangeType.record, record.childId);
    return record;
  }

  Future<void> revertVaccination({
    required String childId,
    required String scheduleId,
    String? reason,
    String? revertedBy,
  }) async {
    final schedules = await getSchedules(childId);
    final sched = schedules.firstWhere((s) => s.id == scheduleId);
    final isPast = sched.scheduledDate.isBefore(DateTime.now());
    final newStatus = isPast ? VaccineStatus.overdue : VaccineStatus.upcoming;
    final updated = sched.copyWith(
      status: newStatus,
      clearDateGiven: true,
      remarks: reason != null ? 'Reverted: $reason' : null,
    );
    await updateSchedule(updated);
    if (AppConfig.useMockData) {
      MockData.records.removeWhere(
        (r) => r.childId == childId && r.vaccineId == sched.vaccineId,
      );
      await _persistRecordsLocally();
    } else {
      await Supabase.instance.client
          .from('immunization_records')
          .delete()
          .match({'child_id': childId, 'vaccine_id': sched.vaccineId});
    }
    notifyDataChanged(DataChangeType.record, childId);
  }

  Future<void> updateVaccinationRecord({
    required String childId,
    required String scheduleId,
    required DateTime dateGiven,
    String? remarks,
  }) async {
    final schedules = await getSchedules(childId);
    final sched = schedules.firstWhere((s) => s.id == scheduleId);
    final updated = sched.copyWith(
      status: VaccineStatus.completed,
      dateGiven: dateGiven,
      remarks: remarks ?? sched.remarks,
    );
    await updateSchedule(updated);
    if (AppConfig.useMockData) {
      final recIdx = MockData.records.indexWhere(
        (r) => r.childId == childId && r.vaccineId == sched.vaccineId,
      );
      if (recIdx != -1) {
        MockData.records[recIdx] = MockData.records[recIdx].copyWith(
          dateGiven: dateGiven,
          remarks: remarks,
        );
        await _persistRecordsLocally();
      }
    } else {
      await Supabase.instance.client
          .from('immunization_records')
          .update({
            'date_given': dateGiven.toIso8601String(),
            'remarks': remarks,
          })
          .match({'child_id': childId, 'vaccine_id': sched.vaccineId});
    }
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
    await updateSchedule(updated);
    notifyDataChanged(DataChangeType.schedule, childId);
  }

  Future<List<AppNotification>> getNotifications(String userId) async {
    if (AppConfig.useMockData) {
      if (!_hasLoadedPersistedData) await loadPersistedData();
      return MockData.notifications.where((n) => n.userId == userId).toList();
    }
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
    await Supabase.instance.client
        .from('notifications')
        .update({'status': 'read'})
        .eq('id', id);
    notifyDataChanged(DataChangeType.notification, id);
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

    if (AppConfig.useMockData || !AppConfig.isSupabaseConfigured) {
      MockData.notifications.insert(0, notif);
      await _persistNotificationsLocally();
    } else {
      await Supabase.instance.client
          .from('notifications')
          .insert(notif.toJson());
    }

    // Instantly dispatch via real-time push stream
    NotificationService.dispatchPushNotification(notif);
    notifyDataChanged(DataChangeType.notification, notif.id);

    return notif;
  }

  Future<List<AppUser>> getUsers({UserRole? role}) async {
    if (AppConfig.useMockData) {
      if (role == null) return MockData.users;
      return MockData.users.where((u) => u.role == role).toList();
    }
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
    final municipalities = await getMunicipalities();
    final municipality =
        municipalities
            .where((m) => m.id == LocationData.defaultMunicipalityId)
            .firstOrNull ??
        LocationData.defaultMunicipality;
    final brgys = LocationData.barangaysForMunicipality(
      LocationData.defaultMunicipalityId,
    );

    return [
      MunicipalCoverage(
        municipality: municipality,
        totalChildren: brgys.fold(0, (s, b) => s + (b.childCount ?? 0)),
        totalBarangays: brgys.length,
        coveragePercent: municipality.currentCoverage,
        due: 0,
        overdue: 0,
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
    return [];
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
    return [];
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
    return [];
  }

  Future<BarangayAnnouncement> createAnnouncement({
    required String title,
    required String content,
    required String category,
    AnnouncementPriority priority = AnnouncementPriority.normal,
    required String authorName,
    bool isPublished = true,
  }) async {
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
    MockData.announcements.removeWhere((a) => a.id == id);
    await _persistAnnouncementsLocally();
    notifyDataChanged(DataChangeType.announcement, id);
  }

  String generateId() => _uuid.v4();
}
