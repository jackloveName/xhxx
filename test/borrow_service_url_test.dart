import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:xhxx/services/api_client.dart';
import 'package:xhxx/services/mall_api.dart';

class _FakeApiClient extends ApiClient {
  _FakeApiClient(this.response, {this.configResponse});

  final dynamic response;
  final dynamic configResponse;
  String? requestedPath;
  String? configRequestedPath;
  bool? authenticated;
  bool? configAuthenticated;

  @override
  Future<dynamic> get(
    String path, {
    Map<String, String> query = const {},
    bool authenticated = true,
  }) async {
    if (path.startsWith('/mall_admin/ua/app/sys_config/get/value/config/')) {
      configRequestedPath = path;
      configAuthenticated = authenticated;
      return configResponse ?? const {};
    }
    requestedPath = path;
    this.authenticated = authenticated;
    return response;
  }
}

class _FakeUploadApiClient extends ApiClient {
  String? requestedPath;
  Map<String, dynamic>? requestedBody;

  @override
  Future<void> sendVoid(
    String path, {
    String method = 'POST',
    Map<String, String> query = const {},
    dynamic body,
  }) async {
    requestedPath = path;
    requestedBody = body is Map
        ? body.map((key, value) => MapEntry('$key', value))
        : null;
  }
}

void main() {
  setUp(() {
    ApiClient.token = 'test-token';
  });

  tearDown(() {
    ApiClient.token = null;
  });

  test(
    'borrow service uses GET /mall-connect/goods/self/goods/getUrl',
    () async {
      final client = _FakeApiClient({
        'redirectMethod': 'shop',
        'url': 'http:192.168.1.20:8080/goods/h5',
      });
      final api = MallApi(client: client);

      final uri = await api.borrowAgreementUri();

      expect(client.requestedPath, '/mall-connect/goods/self/goods/getUrl');
      expect(client.authenticated, isTrue);
      expect(client.configRequestedPath, isNull);
      expect(uri?.host, '192.168.1.20');
      expect(uri?.port, 8080);
      expect(uri?.query, isEmpty);
      expect(uri?.toString(), 'http://192.168.1.20:8080/goods/h5');
    },
  );

  test('non-shop borrow service uses system http:IP h5DownloadUrl', () async {
    final client = _FakeApiClient(
      'http:192.168.1.20:8080/goods/h5',
      configResponse: {'h5DownloadUrl': 'http:10.0.0.8:9090/service/h5'},
    );
    final api = MallApi(client: client);

    final uri = await api.borrowAgreementUri();

    expect(
      client.configRequestedPath,
      '/mall_admin/ua/app/sys_config/get/value/config/'
      '${Uri.encodeComponent('小花心选')}',
    );
    expect(client.configAuthenticated, isFalse);
    expect(uri?.toString(), startsWith('http://10.0.0.8:9090/service/h5?'));
  });

  test('borrow service preserves token returned by getUrl', () async {
    final client = _FakeApiClient({
      'redirectMethod': 'shop',
      'url': 'https://example.com/goods/h5?token=token-from-get-url',
    });
    final api = MallApi(client: client);

    final uri = await api.borrowAgreementUri();

    expect(
      uri?.toString(),
      'https://example.com/goods/h5?token=token-from-get-url',
    );
  });

  test('keeps shop getUrl hash route URL unchanged', () async {
    const token = 'header.payload.signature-from-hash';
    const rawUrl = 'https://h5app.zhinanyi.com/#/?fastMode=1&token=$token';
    final client = _FakeApiClient({'redirectMethod': 'shop', 'url': rawUrl});
    final api = MallApi(client: client);

    final uri = await api.borrowAgreementUri();

    expect(uri?.toString(), rawUrl);
    expect(uri?.query, isEmpty);
    expect(uri?.fragment, '/?fastMode=1&token=$token');
  });

  test('reads current user contact upload status with GET', () async {
    final client = _FakeApiClient(false);
    final api = MallApi(client: client);

    final stored = await api.getOtherContactStored();

    expect(
      client.requestedPath,
      '/mall-connect/kyc/get_user_own_other_contact',
    );
    expect(client.authenticated, isTrue);
    expect(stored, isFalse);
  });

  test('uploads contacts with userId and JSON string', () async {
    final client = _FakeUploadApiClient();
    final api = MallApi(client: client);
    const contacts = [
      {'name': '张三', 'phone': '13800138000'},
    ];

    await api.uploadOtherContacts(userId: 123, contacts: contacts);

    expect(client.requestedPath, '/mall-connect/kyc/set_other_contact');
    expect(client.requestedBody?['userId'], 123);
    expect(
      jsonDecode(client.requestedBody?['otherContact'] as String),
      contacts,
    );
  });

  test('non-shop H5 address uses system h5DownloadUrl', () async {
    final client = _FakeApiClient(
      {'redirectMethod': 'original', 'url': 'https://get-url.example/h5'},
      configResponse: {
        'paramValue': jsonEncode({
          'h5DownloadUrl': 'https://config.example/h5?from=system',
        }),
      },
    );
    final api = MallApi(client: client);

    final uri = await api.borrowAgreementUri();

    expect(uri?.host, 'config.example');
    expect(uri?.path, '/h5');
    expect(uri?.queryParameters['from'], 'system');
    expect(client.requestedPath, '/mall-connect/goods/self/goods/getUrl');
  });

  test('non-shop H5 address never falls back to getUrl url', () async {
    final client = _FakeApiClient({
      'redirectMethod': 'original',
      'url': 'https://get-url.example/h5',
    });
    final api = MallApi(client: client);

    final uri = await api.borrowAgreementUri();

    expect(uri, isNull);
    expect(
      client.configRequestedPath,
      '/mall_admin/ua/app/sys_config/get/value/config/'
      '${Uri.encodeComponent('小花心选')}',
    );
  });
}
