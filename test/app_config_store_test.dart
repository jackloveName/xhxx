import 'package:flutter_test/flutter_test.dart';
import 'package:xhxx/core/app_version.dart';
import 'package:xhxx/services/mall_api.dart';
import 'package:xhxx/stores/app_config_store.dart';

class _FakeMallApi extends MallApi {
  _FakeMallApi(this.payload);

  final Map<String, dynamic> payload;
  int appConfigCalls = 0;

  @override
  Future<dynamic> appConfig() async {
    appConfigCalls++;
    return payload;
  }
}

void main() {
  const updatePayload = <String, dynamic>{
    'androidUpdateType': 1,
    'androidVersion': '9.9.9',
    'androidAppDownloadUrl': 'https://example.com/app.apk',
    'androidVersionDesc': '修复已知问题',
  };

  setUp(() {
    AppVersion.value = '1.0.3';
  });

  test('refresh skips update parsing for non-borrow users', () async {
    final api = _FakeMallApi(updatePayload);
    final store = AppConfigStore(api: api);

    await store.refresh(allowUpdateCheck: false);

    expect(api.appConfigCalls, 1);
    expect(store.update, isNull);
  });

  test('checkUpdate does not request config for non-borrow users', () async {
    final api = _FakeMallApi(updatePayload);
    final store = AppConfigStore(api: api);

    await store.checkUpdate(allowUpdateCheck: false);

    expect(api.appConfigCalls, 0);
    expect(store.update, isNull);
  });

  test('refresh loads update for eligible borrow users', () async {
    final api = _FakeMallApi(updatePayload);
    final store = AppConfigStore(api: api);

    await store.refresh(allowUpdateCheck: true);

    expect(store.update?.version, '9.9.9');
    expect(store.update?.mandatory, isFalse);
  });

  test('refresh clears a previously loaded update when not eligible', () async {
    final api = _FakeMallApi(updatePayload);
    final store = AppConfigStore(api: api);

    await store.refresh(allowUpdateCheck: true);
    expect(store.update, isNotNull);

    await store.refresh(allowUpdateCheck: false);
    expect(store.update, isNull);
  });
}
