import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/json_utils.dart';
import '../core/app_version.dart';
import '../services/mall_api.dart';

class AppConfigStore extends ChangeNotifier {
  AppConfigStore({MallApi? api}) : _api = api ?? MallApi();

  final MallApi _api;
  String? serviceUrl;
  AppUpdateInfo? update;
  bool _checkingUpdate = false;

  Future<void> refresh() async {
    try {
      final raw = await _api.appConfig();
      final payload = _decodePayload(raw);
      final enabled = asBool(payload['serviceSwitch']);
      final link = asNullableString(payload['serviceLink']);
      serviceUrl = enabled && link != null && _safeUri(link) != null
          ? link
          : null;
      update = _parseUpdate(payload);
    } catch (_) {
      serviceUrl = null;
    }
    notifyListeners();
  }

  Future<void> checkUpdate() async {
    if (_checkingUpdate) return;
    _checkingUpdate = true;
    try {
      final raw = await _api.appConfig();
      final next = _parseUpdate(_decodePayload(raw));
      if (next != null && next.version != update?.version) {
        update = next;
        notifyListeners();
      }
    } finally {
      _checkingUpdate = false;
    }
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
    final a = target.split('.').map((e) => asInt(e)).toList();
    final b = current.split('.').map((e) => asInt(e)).toList();
    for (var i = 0; i < (a.length > b.length ? a.length : b.length); i++) {
      final left = i < a.length ? a[i] : 0;
      final right = i < b.length ? b[i] : 0;
      if (left != right) return left > right;
    }
    return false;
  }

  Uri? _safeUri(String value) {
    final uri = Uri.tryParse(value.trim());
    if (uri == null || !{'http', 'https'}.contains(uri.scheme)) return null;
    return uri.host.isEmpty ? null : uri;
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
