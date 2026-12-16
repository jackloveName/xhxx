import 'package:flutter_test/flutter_test.dart';
import 'package:xhxx/core/web_url.dart';

void main() {
  group('WebUrl.tryParseHttp', () {
    test('supports https addresses', () {
      final uri = WebUrl.tryParseHttp(
        'https://loan.example.com/h5/index?from=app',
      );

      expect(uri.toString(), 'https://loan.example.com/h5/index?from=app');
    });

    test('supports http domain addresses', () {
      final uri = WebUrl.tryParseHttp(
        'http://loan.example.com/h5/index?from=app',
      );

      expect(uri.toString(), 'http://loan.example.com/h5/index?from=app');
    });

    test('supports http addresses containing an IP and port', () {
      final uri = WebUrl.tryParseHttp(
        'http://192.168.1.20:8080/h5/index?from=app',
      )!;

      expect(uri.host, '192.168.1.20');
      expect(uri.port, 8080);
      expect(uri.path, '/h5/index');
      expect(uri.queryParameters['from'], 'app');
    });

    test('normalizes http:IP configuration values', () {
      final uri = WebUrl.tryParseHttp('http:192.168.1.20:8080/h5/index');

      expect(uri.toString(), 'http://192.168.1.20:8080/h5/index');
    });

    test('normalizes escaped and quoted configuration values', () {
      final uri = WebUrl.tryParseHttp(
        '"http:\\/\\/192.168.1.20:8080\\/h5?x=1&amp;y=2"',
      );

      expect(uri.toString(), 'http://192.168.1.20:8080/h5?x=1&y=2');
    });

    test('rejects unsupported or incomplete addresses', () {
      expect(WebUrl.tryParseHttp(null), isNull);
      expect(WebUrl.tryParseHttp(''), isNull);
      expect(WebUrl.tryParseHttp('ftp://192.168.1.20/file'), isNull);
      expect(WebUrl.tryParseHttp('http:'), isNull);
    });
  });

  test('matches external third-party resources', () {
    expect(
      WebUrl.isExternalResource('https://apps.apple.com/app/id123'),
      isTrue,
    );
    expect(
      WebUrl.isExternalResource('https://example.com/page?open_external=true'),
      isTrue,
    );
    expect(
      WebUrl.isExternalResource('https://example.com/app.apk?version=1'),
      isTrue,
    );
    expect(
      WebUrl.isExternalResource('https://example.com/install.plist'),
      isTrue,
    );
    expect(WebUrl.isExternalResource('https://example.com/detail'), isFalse);
    expect(
      WebUrl.isExternalResource('http://192.168.1.20:8080/third-party'),
      isFalse,
    );
  });
}
