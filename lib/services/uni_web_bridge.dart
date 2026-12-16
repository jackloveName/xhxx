import 'dart:convert';

/// Compatibility bridge for H5 pages that use DCloud's uni.webview.js.
abstract final class UniWebBridge {
  static const channelName = 'xhxxUniBridge';

  /// Mirrors the relevant parts of uni.webview.js so both the standard SDK
  /// path and direct window.postMessage calls can reach Flutter.
  static String get compatibilityScript => r'''
    (function () {
      if (window.__xhxxUniBridgeInstalled) return;
      window.__xhxxUniBridgeInstalled = true;

      var nativeChannel = window.xhxxUniBridge;
      function send(payload) {
        if (payload == null) return;
        var data = payload;
        if (typeof data === "string") {
          try { data = JSON.parse(data); } catch (_) {}
        }
        try {
          var text = typeof data === "string" ? data : JSON.stringify(data);
          if (nativeChannel &&
              typeof nativeChannel.postMessage === "function") {
            nativeChannel.postMessage(text);
          } else if (window.xhxxUniBridge &&
              typeof window.xhxxUniBridge.postMessage === "function") {
            window.xhxxUniBridge.postMessage(text);
          }
        } catch (_) {}
      }

      function forward(payload) {
        if (payload == null) return;
        send(payload);
      }

      function handleWindowMessage(payload) {
        if (payload == null) return;
        if (typeof payload === "string") {
          try { payload = JSON.parse(payload); } catch (_) { return; }
        }
        if (!payload || typeof payload !== "object") return;
        var data = payload.data;
        var hasDirectAction = Boolean(payload.action);
        var hasNestedAction = Boolean(
          data && typeof data === "object" &&
          (data.action || (Array.isArray(data) && data[0] && data[0].action))
        );
        if (payload.type === "WEB_INVOKE_APPSERVICE" ||
            hasDirectAction ||
            hasNestedAction) {
          send(payload);
        }
      }

      window.__uniapp_x_postMessage = forward;
      window.__dcloud_weex_postMessage = forward;
      window.__uniapp_x_postMessageToService = handleWindowMessage;
      window.__dcloud_weex_postMessageToService = handleWindowMessage;

      var uniService = window.__uniapp_x_ || {};
      uniService.postMessage = forward;
      uniService.postMessageToService = handleWindowMessage;
      window.__uniapp_x_ = uniService;

      var weexService = window.__dcloud_weex_ || {};
      weexService.postMessage = forward;
      weexService.postMessageToService = handleWindowMessage;
      window.__dcloud_weex_ = weexService;

      var uniObject = window.uni;
      if (!uniObject ||
          (typeof uniObject !== "object" && typeof uniObject !== "function")) {
        uniObject = {};
        window.uni = uniObject;
      }
      uniObject.postMessage = forward;
      uniObject.webView = uniObject.webView || {};
      uniObject.webView.postMessage = forward;
      if (typeof uniObject.webView.getEnv !== "function") {
        uniObject.webView.getEnv = function (callback) {
          try {
            if (typeof callback === "function") callback({ uvue: true });
          } catch (_) {}
        };
      }

      window.addEventListener("message", function (event) {
        handleWindowMessage(event && event.data);
      }, false);
      document.addEventListener("WEB_INVOKE_APPSERVICE", function (event) {
        send(event && (event.detail || event));
      }, false);
    })();
  ''';

  /// Accepts direct payloads, event wrappers, arrays, JSON strings and the
  /// standard uni.webview.js WEB_INVOKE_APPSERVICE envelope.
  static Map<String, dynamic>? parseMessage(Object? raw) {
    var current = raw;
    for (var depth = 0; depth < 10; depth++) {
      if (current is String) {
        try {
          current = jsonDecode(current);
        } catch (_) {
          return null;
        }
        continue;
      }
      if (current is List) {
        if (current.isEmpty) return null;
        current = current.first;
        continue;
      }
      if (current is! Map) return null;

      final payload = current.map((key, value) => MapEntry('$key', value));
      if ('${payload['action'] ?? ''}'.trim().isNotEmpty) return payload;

      final detail = payload['detail'];
      if (detail is Map && detail['data'] != null) {
        current = detail['data'];
        continue;
      }
      if (detail != null) {
        current = detail;
        continue;
      }

      if (payload['type'] == 'WEB_INVOKE_APPSERVICE') {
        final envelope = payload['data'];
        if (envelope is Map &&
            envelope['name'] == 'postMessage' &&
            envelope['arg'] != null) {
          current = envelope['arg'];
          continue;
        }
        if (envelope != null) {
          current = envelope;
          continue;
        }
      }

      final arg = payload['arg'];
      if (arg != null) {
        if (arg is Map && arg['data'] != null) {
          current = arg['data'];
        } else {
          current = arg;
        }
        continue;
      }

      final args = payload['args'];
      if (args is Map && args['data'] != null) {
        current = args['data'];
        continue;
      }

      if (payload['data'] != null) {
        current = payload['data'];
        continue;
      }
      return null;
    }
    return null;
  }

  static int? contactRequirement(Map<String, dynamic> payload) {
    if ('${payload['action'] ?? ''}'.trim() != 'needOtherConstact') {
      return null;
    }
    final primary = payload['needOtherConstact'];
    final raw = primary != null && '$primary'.trim().isNotEmpty
        ? primary
        : payload['value'];
    if (raw == null || '$raw'.trim().isEmpty) return null;
    if (raw is num) {
      if (!raw.isFinite) return null;
      return raw.toInt();
    }
    final parsed = double.tryParse('$raw'.trim());
    if (parsed == null || !parsed.isFinite) return null;
    return parsed.toInt();
  }

  static String? thirdPartyTarget(Map<String, dynamic> payload) {
    if ('${payload['action'] ?? ''}'.trim() != 'three') return null;
    final raw = payload['path'] ?? payload['url'];
    final target = '${raw ?? ''}'.trim();
    return target.isEmpty ? null : target;
  }
}
