import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/json_utils.dart';
import '../core/app_version.dart';
import '../core/web_url.dart';
import '../services/mall_api.dart';

class AppConfigStore extends ChangeNotifier {
  AppConfigStore({MallApi? api}) : _api = api ?? MallApi();

  static const _minimumCheckInterval = Duration(seconds: 10);

  final MallApi _api;
  String? serviceUrl;
  AppUpdateInfo? update;
  bool _checkingUpdate = false;
  DateTime? _lastUpdateCheckAt;

  Future<void> refresh({bool allowUpdateCheck = true}) async {
    final shouldCheckUpdate = allowUpdateCheck && _canCheckUpdate();
    if (shouldCheckUpdate) _lastUpdateCheckAt = DateTime.now();
    try {
      final raw = await _api.appConfig();
      final payload = _decodePayload(raw);
      final enabled = asBool(payload['serviceSwitch']);
      final link = asNullableString(payload['serviceLink']);
      serviceUrl = enabled && link != null && _safeUri(link) != null
          ? link
          : null;
      if (shouldCheckUpdate) {
        update = _parseUpdate(payload);
      } else if (!allowUpdateCheck) {
        update = null;
      }
    } catch (_) {
      serviceUrl = null;
    }
    notifyListeners();
  }

  void clearUpdate() {
    if (update == null) return;
    update = null;
    notifyListeners();
  }

  Future<void> checkUpdate({
    bool force = false,
    bool allowUpdateCheck = true,
  }) async {
    if (!allowUpdateCheck) {
      clearUpdate();
      return;
    }
    if (_checkingUpdate) return;
    if (!force && !_canCheckUpdate()) return;
    _checkingUpdate = true;
    _lastUpdateCheckAt = DateTime.now();
    try {
      final raw = await _api.appConfig();
      final next = _parseUpdate(_decodePayload(raw));
      update = next;
      notifyListeners();
    } catch (_) {
      // Keep the last successful update state; a transient network failure
      // should not force an old prompt or crash the current page.
    } finally {
      _checkingUpdate = false;
    }
  }

  bool _canCheckUpdate() {
    final lastCheck = _lastUpdateCheckAt;
    return lastCheck == null ||
        DateTime.now().difference(lastCheck) >= _minimumCheckInterval;
  }

  Map<String, dynamic> _decodePayload(dynamic raw) {
    if (raw is Map) return asMap(raw);
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        return asMap(jsonDecode(raw));
      } catch (_) {}
    }
    return const {};
  }

  AppUpdateInfo? _parseUpdate(Map<String, dynamic> payload) {
    final type = asInt(payload['androidUpdateType']);
    final version = asNullableString(payload['androidVersion']);
    final url =
        asNullableString(payload['androidAppDownloadUrl']) ??
        asNullableString(payload['h5DownloadUrl']);
    if (!{1, 2}.contains(type) || version == null || url == null) return null;
    if (!_isNewer(version, AppVersion.value)) return null;
    final uri = _safeUri(url);
    if (uri == null) return null;
    return AppUpdateInfo(
      version: version,
      mandatory: type == 2,
      url: uri,
      description: asString(payload['androidVersionDesc'], '优化使用体验并修复已知问题。'),
    );
  }

  bool _isNewer(String target, String current) {
    final a = target.trim().split('.').map(_versionPart).toList();
    final b = current.trim().split('.').map(_versionPart).toList();
    for (var i = 0; i < (a.length > b.length ? a.length : b.length); i++) {
      final left = i < a.length ? a[i] : 0;
      final right = i < b.length ? b[i] : 0;
      if (left != right) return left > right;
    }
    return false;
  }

  int _versionPart(String value) {
    final match = RegExp(r'^\d+').firstMatch(value.trim());
    return match == null ? 0 : int.tryParse(match.group(0)!) ?? 0;
  }

  Uri? _safeUri(String value) {
    return WebUrl.tryParseHttp(value);
  }
}

class AppUpdateInfo {
  const AppUpdateInfo({
    required this.version,
    required this.mandatory,
    required this.url,
    required this.description,
  });

  final String version;
  final bool mandatory;
  final Uri url;
  final String description;
}
