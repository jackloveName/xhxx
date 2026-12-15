import 'package:flutter/painting.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:webview_flutter/webview_flutter.dart';

abstract final class SessionDataCleaner {
  static Future<void> clear() async {
    try {
      await WebViewCookieManager().clearCookies();
    } catch (_) {}

    try {
      final controller = WebViewController();
      await controller.clearCache();
      await controller.clearLocalStorage();
    } catch (_) {}

    try {
      PaintingBinding.instance.imageCache
        ..clear()
        ..clearLiveImages();
      await DefaultCacheManager().emptyCache();
    } catch (_) {}
  }
}
