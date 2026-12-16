abstract final class WebUrl {
  static bool isExternalResource(String? value) {
    return RegExp(
      r'apps\.apple\.com|open_external=true|\.(?:apk|plist)(?:$|[?#])',
      caseSensitive: false,
    ).hasMatch(value?.trim() ?? '');
  }

  static Uri? tryParseHttp(String? value) {
    if (value == null) return null;

    var text = value.trim();
    if (text.isEmpty) return null;

    text = text
        .replaceAll('&amp;', '&')
        .replaceAll(r'\/', '/')
        .replaceAll(r'\:', ':');
    if (text.length >= 2 &&
        (text.startsWith('"') || text.startsWith("'")) &&
        text.substring(0, 1) == text.substring(text.length - 1)) {
      text = text.substring(1, text.length - 1).trim();
    }

    final schemeMatch = RegExp(
      r'^(https?):',
      caseSensitive: false,
    ).firstMatch(text);
    if (schemeMatch == null) return null;

    final scheme = schemeMatch.group(1)!.toLowerCase();
    var rest = text.substring(schemeMatch.end);
    rest = rest.replaceFirst(RegExp(r'^[/\\]+'), '');
    if (rest.isEmpty) return null;

    // Some backend configurations store values such as "http:192.0.2.8".
    // Browsers and Android WebView require the hierarchical "http://" form.
    final normalized = '$scheme://$rest';
    final uri = Uri.tryParse(normalized);
    if (uri == null || uri.host.trim().isEmpty) return null;
    return uri;
  }
}
