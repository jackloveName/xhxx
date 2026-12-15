import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import '../services/api_client.dart';
import '../services/mall_api.dart';
import '../services/session_data_cleaner.dart';

class SessionStore extends ChangeNotifier {
  SessionStore({MallApi? api}) : _api = api ?? MallApi();

  static const _tokenKey = 'session.token';
  static const _profileKey = 'session.profile';
  static const _avatarOverrideKey = 'session.avatar.override';
  static const _nicknameOverrideKey = 'session.nickname.override';

  final MallApi _api;
  String? _token;
  UserProfile? _profile;
  String? _avatarOverride;
  String? _nicknameOverride;
  bool _initialized = false;

  String? get token => _token;
  UserProfile? get profile => _profile;
  bool get initialized => _initialized;
  bool get isLoggedIn => _token?.isNotEmpty == true;
  bool get borrowEnabled => isLoggedIn && _profile?.borrowFlag == 1;

  Future<void> initialize() async {
    if (_initialized) return;
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString(_tokenKey);
    _avatarOverride = prefs.getString(_avatarOverrideKey);
    _nicknameOverride = prefs.getString(_nicknameOverrideKey);
    ApiClient.token = _token;
    final rawProfile = prefs.getString(_profileKey);
    if (rawProfile != null) {
      try {
        _profile = UserProfile.fromJson(
          (jsonDecode(rawProfile) as Map).cast<String, dynamic>(),
        );
      } catch (_) {
        _profile = null;
      }
    }
    if (_profile != null) _profile = _mergeOverrides(_profile!);
    _initialized = true;
    notifyListeners();
  }

  Future<void> signIn(String token, UserProfile? profile) async {
    _token = token;
    ApiClient.token = token;
    _profile = profile == null ? null : _mergeOverrides(profile);
    await _persist();
    notifyListeners();
  }

  Future<void> refreshProfile({bool fresh = false}) async {
    if (!isLoggedIn) return;
    try {
      final profile = await _api.userInfo(fresh: fresh);
      _clearOverridesMatchingServer(profile);
      _profile = _mergeOverrides(profile);
      await _persist();
      notifyListeners();
    } catch (_) {
      // A temporary profile refresh failure must not invalidate the session.
    }
  }

  Future<void> patchProfile({String? nickName, String? pic}) async {
    if (nickName != null) _nicknameOverride = nickName;
    if (pic != null) _avatarOverride = pic;
    if (_profile != null) {
      _profile = _profile!.patched(nickName: nickName, pic: pic);
    }
    final prefs = await SharedPreferences.getInstance();
    if (nickName != null) {
      await prefs.setString(_nicknameOverrideKey, nickName);
    }
    if (pic != null) await prefs.setString(_avatarOverrideKey, pic);
    await _persist();
    notifyListeners();
  }

  Future<void> signOut() async {
    _token = null;
    _profile = null;
    _avatarOverride = null;
    _nicknameOverride = null;
    ApiClient.token = null;
    final prefs = await SharedPreferences.getInstance();
    await Future.wait([
      prefs.remove(_tokenKey),
      prefs.remove(_profileKey),
      prefs.remove(_avatarOverrideKey),
      prefs.remove(_nicknameOverrideKey),
      SessionDataCleaner.clear(),
    ]);
    notifyListeners();
  }

  UserProfile _mergeOverrides(UserProfile profile) =>
      profile.patched(nickName: _nicknameOverride, pic: _avatarOverride);

  void _clearOverridesMatchingServer(UserProfile profile) {
    if (_nicknameOverride != null && profile.nickName == _nicknameOverride) {
      _nicknameOverride = null;
    }
    if (_avatarOverride != null && profile.avatarPath == _avatarOverride) {
      _avatarOverride = null;
    }
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    if (_token == null) {
      await prefs.remove(_tokenKey);
    } else {
      await prefs.setString(_tokenKey, _token!);
    }
    if (_profile == null) {
      await prefs.remove(_profileKey);
    } else {
      await prefs.setString(_profileKey, jsonEncode(_profile!.toJson()));
    }
  }
}
