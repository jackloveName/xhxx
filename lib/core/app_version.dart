import 'package:package_info_plus/package_info_plus.dart';

abstract final class AppVersion {
  static String value = '1.0.3';

  static Future<void> load() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (info.version.isNotEmpty) value = info.version;
    } catch (_) {
      // Keep the pubspec version fallback when platform metadata is unavailable.
    }
  }
}
