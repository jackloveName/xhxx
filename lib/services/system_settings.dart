import 'package:flutter/services.dart';

abstract final class SystemSettings {
  static const _channel = MethodChannel('com.app.rhxj/system_settings');

  static Future<bool> openNotificationSettings() async {
    try {
      return await _channel.invokeMethod<bool>('openNotifications') ?? false;
    } on PlatformException {
      return false;
    }
  }

  static Future<
    ({
      String? name,
      String? address,
      String? province,
      String? city,
      String? area,
      String? detail,
    })?
  >
  reverseGeocodeDetails({
    required double latitude,
    required double longitude,
  }) async {
    try {
      final value = await _channel.invokeMapMethod<String, dynamic>(
        'reverseGeocode',
        {'latitude': latitude, 'longitude': longitude},
      );
      if (value == null) return null;
      String? text(String key) {
        final result = value[key]?.toString().trim();
        return result == null || result.isEmpty ? null : result;
      }

      return (
        name: text('name'),
        address: text('address'),
        province: text('province'),
        city: text('city'),
        area: text('area'),
        detail: text('detail'),
      );
    } on PlatformException {
      return null;
    }
  }
}
