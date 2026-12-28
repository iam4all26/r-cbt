import 'dart:convert';
import 'dart:math';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api.dart';
import 'models.dart';

/// loading: reading what is saved on the device. needSchool: no school chosen yet. ready: a school is set (students can sit exams).
enum Phase { loading, needSchool, ready }

class AppState {
  final Phase phase;
  final School? school;

  /// Set only while a staff member (admin or ICT officer) is signed in.
  final Profile? profile;
  final String? notice;

  const AppState({required this.phase, this.school, this.profile, this.notice});

  AppState copyWith({
    Phase? phase,
    School? school,
    Profile? profile,
    String? notice,
    bool clearProfile = false,
    bool clearNotice = false,
  }) =>
      AppState(
        phase: phase ?? this.phase,
        school: school ?? this.school,
        profile: clearProfile ? null : (profile ?? this.profile),
        notice: clearNotice ? null : (notice ?? this.notice),
      );
}

final prefsProvider = Provider<SharedPreferences>((ref) => throw UnimplementedError('prefs'));
final apiProvider = Provider<ApiClient>((ref) => ApiClient());
final appProvider = NotifierProvider<AppController, AppState>(AppController.new);

/// Only the admin and the ICT officer may use the staff side of this app.
const kCbtStaffRoles = ['admin', 'super_admin', 'ict_officer'];

class AppController extends Notifier<AppState> {
  static const _kSchool = 'school_v1';
  static const _kProfile = 'profile_v1';
  static const _kDeviceId = 'staff_device_id_v1';
  static const _kToken = 'token_v1';

  final FlutterSecureStorage _secure = const FlutterSecureStorage();
  String? _token;

  SharedPreferences get _prefs => ref.read(prefsProvider);
  ApiClient get _api => ref.read(apiProvider);

  @override
  AppState build() {
    final school = _readSchool();
    Future.microtask(_boot);
    return AppState(phase: Phase.loading, school: school);
  }

  // ---------- storage ----------

  School? _readSchool() {
    try {
      final s = _prefs.getString(_kSchool);
      if (s == null) return null;
      final sc = School.fromJson(Map<String, dynamic>.from(jsonDecode(s) as Map));
      return sc.apiBase.isEmpty ? null : sc;
    } catch (_) {
      return null;
    }
  }

  Profile? _readProfile() {
    try {
      final s = _prefs.getString(_kProfile);
      if (s == null) return null;
      return Profile(Map<String, dynamic>.from(jsonDecode(s) as Map));
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveSchool(School s) => _prefs.setString(_kSchool, jsonEncode(s.toJson()));

  String _deviceId() {
    var id = _prefs.getString(_kDeviceId);
    if (id == null) {
      final r = Random.secure();
      id = List.generate(24, (_) => r.nextInt(16).toRadixString(16)).join();
      _prefs.setString(_kDeviceId, id);
    }
    return id;
  }

  Future<void> _clearSession() async {
    _token = null;
    try {
      await _secure.delete(key: _kToken);
    } catch (_) {}
    await _prefs.remove(_kProfile);
  }

  // ---------- start up ----------

  Future<void> _boot() async {
    final school = state.school;
    if (school == null) {
      state = const AppState(phase: Phase.needSchool);
      return;
    }
    try {
      _token = await _secure.read(key: _kToken);
    } catch (_) {
      _token = null;
    }
    final cached = _token == null ? null : _readProfile();
    state = AppState(phase: Phase.ready, school: school, profile: cached);
    _refreshBranding();
  }

  School _applyBranding(School base, Map<String, dynamic> d) => base.copyWith(
        name: d['name']?.toString(),
        logoUrl: d['logo_url']?.toString(),
        colorHex: d['theme_color']?.toString(),
        motto: d['motto']?.toString(),
        isTrial: d['is_trial'] == true,
        periodName: d['period_name']?.toString(),
      );

  /// Keeps the school's name, logo and colour fresh. Silent: with no internet the saved ones stay.
  Future<void> _refreshBranding() async {
    final s = state.school;
    if (s == null) return;
    try {
      final d = await _api.request('GET', s.apiBase, 'branding');
      if (d is Map) {
        final updated = _applyBranding(s, Map<String, dynamic>.from(d));
        await _saveSchool(updated);
        if (state.school?.code == s.code) state = state.copyWith(school: updated);
      }
    } catch (_) {}
  }

  // ---------- school ----------

  /// Finds a school from its code and loads its branding. Does not save anything.
  Future<School> lookupSchool(String input) async {
    final code = input.trim().toLowerCase();
    final d = await _api.request('GET', kGlobalBase, 'schools/lookup', query: {'code': code});
    final m = Map<String, dynamic>.from(d as Map);
    var school = School(
      name: (m['name'] ?? '').toString(),
      code: (m['code'] ?? code).toString(),
      apiBase: (m['api_base'] ?? '').toString(),
      logoUrl: m['logo_url']?.toString(),
      expired: m['status'] == 'expired',
    );
    if (school.apiBase.isEmpty) {
      throw ApiException(0, 'bad_response', 'The server sent an unexpected reply.');
    }
    try {
      final b = await _api.request('GET', school.apiBase, 'branding');
      if (b is Map) school = _applyBranding(school, Map<String, dynamic>.from(b));
    } catch (_) {}
    return school;
  }

  Future<void> selectSchool(School school) async {
    if (state.school?.code != school.code) await _clearSession();
    await _saveSchool(school);
    state = AppState(phase: Phase.ready, school: school);
  }

  /// Staff only (the button is on the staff screen).
  Future<void> changeSchool() async {
    try {
      await _api.request('POST', state.school?.apiBase ?? '', 'auth/logout', body: {}, token: _token);
    } catch (_) {}
    await _clearSession();
    await _prefs.remove(_kSchool);
    state = const AppState(phase: Phase.needSchool);
  }

  // ---------- staff sign in / out ----------

  /// Signs in the admin or ICT officer. Anyone else is signed straight out again.
  Future<void> login(String loginId, String password) async {
    final school = state.school!;
    final d = await _api.request('POST', school.apiBase, 'auth/login', body: {
      'login_id': loginId.trim(),
      'password': password,
      'device_name': 'R CBT app',
      'device_id': _deviceId(),
    });
    final m = Map<String, dynamic>.from(d as Map);
    final token = m['token'].toString();
    final raw = Map<String, dynamic>.from(m['profile'] as Map);
    final p = Profile(raw);
    if (p.type != 'staff' || !p.roles.any(kCbtStaffRoles.contains)) {
      try {
        await _api.request('POST', school.apiBase, 'auth/logout', body: {}, token: token);
      } catch (_) {}
      throw ApiException(403, 'forbidden', 'Only the admin or the ICT officer can use the staff side of this app.');
    }
    _token = token;
    try {
      await _secure.write(key: _kToken, value: token);
    } catch (_) {}
    await _prefs.setString(_kProfile, jsonEncode(raw));
    state = state.copyWith(profile: p, clearNotice: true);
  }

  Future<void> logout() async {
    final school = state.school;
    if (school != null && _token != null) {
      try {
        await _api.request('POST', school.apiBase, 'auth/logout', body: {}, token: _token);
      } catch (_) {}
    }
    await _clearSession();
    state = AppState(phase: Phase.ready, school: school);
  }

  /// The staff token, for loading protected pictures (an Authorization header).
  String? get staffToken => _token;

  /// Sends a picture with the staff token (multipart).
  Future<dynamic> authedUpload(String path, {required String fileField, required List<int> bytes, required String filename, Map<String, String> fields = const {}}) async {
    final school = state.school;
    if (school == null || _token == null) {
      throw ApiException(401, 'unauthenticated', 'Please sign in.');
    }
    return _api.upload(school.apiBase, path, fileField: fileField, bytes: bytes, filename: filename, fields: fields, token: _token);
  }

  /// A request that carries the staff token. A rejected token signs the staff member out.
  Future<dynamic> authed(String method, String path, {Map<String, dynamic>? query, Map<String, dynamic>? body}) async {
    final school = state.school;
    if (school == null || _token == null) {
      throw ApiException(401, 'unauthenticated', 'Please sign in.');
    }
    try {
      return await _api.request(method, school.apiBase, path, query: query, body: body, token: _token);
    } on ApiException catch (e) {
      if (e.isUnauthenticated) {
        await _clearSession();
        state = AppState(phase: Phase.ready, school: school, notice: 'Your session has ended. Please sign in again.');
      }
      rethrow;
    }
  }
}
