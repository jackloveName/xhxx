import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/json_utils.dart';
import '../models/models.dart';
import '../services/mall_api.dart';

enum BorrowVerificationState { unavailable, loading, pending, verified, failed }

class BorrowStore extends ChangeNotifier {
  BorrowStore({MallApi? api}) : _api = api ?? MallApi();

  final MallApi _api;
  Uri? _serviceUri;
  Map<String, dynamic>? _serviceData;
  bool? _otherContactStored;
  bool _serviceUriAttempted = false;
  int? _serviceUriProfileId;
  Future<void>? _serviceRefreshFuture;

  BorrowVerificationState state = BorrowVerificationState.unavailable;
  bool verified = false;
  BorrowCopy copy = BorrowCopy.fallback;
  List<BorrowVerificationStep> steps = const [];

  Uri? get serviceUri => _serviceUri;
  Map<String, dynamic>? get serviceData => _serviceData;
  bool? get otherContactStored => _otherContactStored;
  bool get hasServiceData => _serviceData != null && _serviceData!.isNotEmpty;

  String? get redirectMethod =>
      asNullableString(_findServiceValue(_serviceData, 'redirectMethod'));

  bool get usesShopContactFlow => redirectMethod == 'shop';

  int? get needOtherConstact {
    final value = _findServiceValue(_serviceData, 'needOtherConstact');
    if (value == null) return null;
    return asInt(value);
  }

  int? get quotaAmount {
    if (!verified) return null;
    return copy.verified.quotaAmount;
  }

  Future<void> refresh(UserProfile? profile) async {
    if (profile?.borrowFlag != 1) {
      reset();
      return;
    }
    if (state == BorrowVerificationState.loading) return;
    state = BorrowVerificationState.loading;
    notifyListeners();
    copy = await _fetchCopy();
    try {
      steps = await _api.borrowVerification();
      verified = steps.isNotEmpty && steps.every((step) => step.verified);
      state = verified
          ? BorrowVerificationState.verified
          : BorrowVerificationState.pending;
    } catch (_) {
      steps = const [];
      verified = false;
      state = BorrowVerificationState.failed;
    }
    notifyListeners();
  }

  Future<void> refreshServiceUri(UserProfile? profile, {bool force = false}) {
    if (profile?.borrowFlag != 1) {
      return _refreshServiceUri(profile, force: force);
    }
    final pending = _serviceRefreshFuture;
    if (pending != null) return pending;
    final future = _refreshServiceUri(profile, force: force);
    _serviceRefreshFuture = future;
    return future.whenComplete(() {
      if (identical(_serviceRefreshFuture, future)) {
        _serviceRefreshFuture = null;
      }
    });
  }

  Future<void> _refreshServiceUri(
    UserProfile? profile, {
    bool force = false,
  }) async {
    if (profile?.borrowFlag != 1) {
      _serviceUri = null;
      _serviceData = null;
      _otherContactStored = null;
      _serviceUriAttempted = false;
      _serviceUriProfileId = null;
      return;
    }
    if (!force && _serviceUriAttempted && _serviceUriProfileId == profile?.id) {
      return;
    }
    _serviceUriAttempted = true;
    _serviceUriProfileId = profile?.id;
    try {
      final serviceResult = await _api.borrowServiceResult();
      final serviceData = _parseServiceData(serviceResult.raw);
      final serviceRedirectMethod = asNullableString(
        _findServiceValue(serviceData, 'redirectMethod'),
      );
      _serviceUri = serviceResult.uri;
      _serviceData = serviceData;

      if (serviceRedirectMethod == 'shop') {
        try {
          _otherContactStored = await _api.getOtherContactStored();
        } catch (_) {
          if (force) _otherContactStored = null;
        }
      } else {
        _otherContactStored = null;
      }
    } catch (_) {
      if (force) {
        _serviceUri = null;
        _serviceData = null;
        _otherContactStored = null;
      }
    }
  }

  Map<String, dynamic>? _parseServiceData(dynamic raw) {
    if (raw is Map) return asMap(raw);
    if (raw is String) {
      try {
        final decoded = jsonDecode(raw);
        return decoded is Map ? asMap(decoded) : null;
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  dynamic _findServiceValue(dynamic value, String key, [int depth = 0]) {
    if (value == null || depth > 6) return null;
    if (value is String) {
      try {
        return _findServiceValue(jsonDecode(value), key, depth + 1);
      } catch (_) {
        return null;
      }
    }
    if (value is! Map) return null;
    final payload = asMap(value);
    final direct = payload[key];
    if (direct != null) return direct;
    for (final nestedKey in const ['data', 'result', 'value']) {
      final nested = _findServiceValue(payload[nestedKey], key, depth + 1);
      if (nested != null) return nested;
    }
    return null;
  }

  Future<void> ensureServiceData(
    UserProfile? profile, {
    bool force = false,
  }) async {
    if (profile?.borrowFlag != 1) return;
    if (!force &&
        _serviceUri != null &&
        _serviceData != null &&
        (!usesShopContactFlow || _otherContactStored != null)) {
      return;
    }
    await refreshServiceUri(profile, force: true);
  }

  void markOtherContactStored() {
    _otherContactStored = true;
  }

  Future<Uri?> resolveServiceUri({bool refresh = false}) async {
    if (!refresh && _serviceUri != null) return _serviceUri;
    final result = await _api.borrowServiceResult();
    _serviceUri = result.uri;
    _serviceData = _parseServiceData(result.raw);
    if (redirectMethod != 'shop') _otherContactStored = null;
    return result.uri;
  }

  void reset() {
    _serviceUri = null;
    _serviceData = null;
    _otherContactStored = null;
    _serviceUriAttempted = false;
    _serviceUriProfileId = null;
    _serviceRefreshFuture = null;
    state = BorrowVerificationState.unavailable;
    verified = false;
    steps = const [];
    copy = BorrowCopy.fallback;
    notifyListeners();
  }

  Future<BorrowCopy> _fetchCopy() async {
    try {
      return await _api.borrowCopy();
    } catch (_) {
      return copy.serviceBadgeText.isEmpty ? BorrowCopy.fallback : copy;
    }
  }
}
