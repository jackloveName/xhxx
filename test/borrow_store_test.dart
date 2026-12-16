import 'package:flutter_test/flutter_test.dart';
import 'package:xhxx/services/api_client.dart';
import 'package:xhxx/models/models.dart';
import 'package:xhxx/services/mall_api.dart';
import 'package:xhxx/stores/borrow_store.dart';

class _FakeBorrowApi extends MallApi {
  _FakeBorrowApi({this.redirectMethod = 'shop'});

  final String? redirectMethod;
  int serviceUriCalls = 0;
  int contactStatusCalls = 0;
  bool contactStored = false;

  @override
  Future<({dynamic raw, Uri? uri})> borrowServiceResult() async {
    serviceUriCalls++;
    final uri = Uri.parse('https://example.com/borrow?call=$serviceUriCalls');
    return (
      raw: {
        'url': uri.toString(),
        'needOtherConstact': 2,
        if (redirectMethod != null) 'redirectMethod': redirectMethod,
      },
      uri: uri,
    );
  }

  @override
  Future<bool> getOtherContactStored() async {
    contactStatusCalls++;
    return contactStored;
  }
}

class _FailingBorrowApi extends _FakeBorrowApi {
  @override
  Future<({dynamic raw, Uri? uri})> borrowServiceResult() async {
    throw Exception('getUrl failed');
  }
}

void main() {
  test('borrow fallback copy does not contain fake quota data', () {
    expect(BorrowCopy.fallback.verified.quotaAmount, isNull);
    expect(BorrowCopy.fallback.verified.amountText, '--');
  });

  test('borrow service URL is only requested for borrowFlag == 1', () async {
    final api = _FakeBorrowApi();
    final store = BorrowStore(api: api);

    await store.refreshServiceUri(const UserProfile(id: 1, borrowFlag: 0));
    expect(api.serviceUriCalls, 0);
    expect(store.serviceUri, isNull);

    await store.refreshServiceUri(const UserProfile(id: 1, borrowFlag: 1));
    expect(api.serviceUriCalls, 1);
    expect(api.contactStatusCalls, 1);
    expect(store.serviceUri?.host, 'example.com');
    expect(store.redirectMethod, 'shop');
    expect(store.needOtherConstact, 2);
    expect(store.otherContactStored, isFalse);
    expect(store.usesShopContactFlow, isTrue);

    await store.refreshServiceUri(
      const UserProfile(id: 1, borrowFlag: 1),
      force: true,
    );
    expect(store.serviceUri?.queryParameters['call'], '2');
    expect(store.otherContactStored, isFalse);
    expect(api.contactStatusCalls, 2);
  });

  test('home refresh reuses cached URL unless forced', () async {
    final api = _FakeBorrowApi();
    final store = BorrowStore(api: api);
    const profile = UserProfile(id: 2, borrowFlag: 1);

    await store.refreshServiceUri(profile);
    await store.refreshServiceUri(profile);
    expect(api.serviceUriCalls, 1);
    expect(api.contactStatusCalls, 1);

    await store.refreshServiceUri(profile, force: true);
    expect(api.serviceUriCalls, 2);
    expect(api.contactStatusCalls, 2);
    expect(store.resolveServiceUri(), completion(store.serviceUri));
    expect(api.serviceUriCalls, 2);
  });

  test(
    'contact status is not requested unless redirectMethod is shop',
    () async {
      final api = _FakeBorrowApi(redirectMethod: 'original');
      final store = BorrowStore(api: api);
      const profile = UserProfile(id: 4, borrowFlag: 1);

      await store.refreshServiceUri(profile);

      expect(api.serviceUriCalls, 1);
      expect(api.contactStatusCalls, 0);
      expect(store.redirectMethod, 'original');
      expect(store.otherContactStored, isNull);
      expect(store.usesShopContactFlow, isFalse);

      await store.refreshServiceUri(profile, force: true);
      expect(api.serviceUriCalls, 2);
      expect(api.contactStatusCalls, 0);
    },
  );

  test('missing redirectMethod also skips contact status', () async {
    final api = _FakeBorrowApi(redirectMethod: null);
    final store = BorrowStore(api: api);

    await store.refreshServiceUri(const UserProfile(id: 5, borrowFlag: 1));

    expect(store.redirectMethod, isNull);
    expect(store.otherContactStored, isNull);
    expect(api.contactStatusCalls, 0);
  });

  test('getUrl error does not clear login token', () async {
    ApiClient.token = 'keep-login-token';
    final api = _FailingBorrowApi();
    final store = BorrowStore(api: api);

    await store.refreshServiceUri(const UserProfile(id: 3, borrowFlag: 1));

    expect(store.serviceUri, isNull);
    expect(store.otherContactStored, isNull);
    expect(api.contactStatusCalls, 0);
    expect(ApiClient.token, 'keep-login-token');
    ApiClient.token = null;
  });
}
