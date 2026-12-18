import 'dart:convert';

import 'package:encrypt/encrypt.dart';

import '../core/app_config.dart';
import '../core/app_version.dart';
import '../core/json_utils.dart';
import '../core/web_url.dart';
import '../models/models.dart';
import 'api_client.dart';

class MallApi {
  MallApi({ApiClient? client}) : api = client ?? ApiClient();

  final ApiClient api;

  Future<List<Category>> categories() async {
    final data = await api.get(
      '/mall_product/ua/category/category_list',
      query: const {'shopId': '0', 'parentId': '0'},
    );
    return asList(data)
        .map((e) => Category.fromJson(asMap(e)))
        .where((e) => e.enabled)
        .toList();
  }

  Future<SearchPageData> search({
    required int primaryCategoryId,
    int page = 1,
    int pageSize = 10,
    String? keyword,
    int sort = 1,
  }) async {
    final data = await api.get(
      '/mall_search/ua/search/page',
      query: {
        'pageNum': '$page',
        'pageSize': '$pageSize',
        'needActivity': '1',
        'primaryCategoryId': '$primaryCategoryId',
        'sort': '$sort',
        'appDisplay': '1',
        if (keyword?.trim().isNotEmpty == true) 'keyword': keyword!.trim(),
      },
    );
    return SearchPageData.fromJson(asMap(data));
  }

  Future<ProductDetail> productDetail(int spuId) async {
    final data = await api.get(
      '/mall_product/ma/spu/prod_info',
      query: {'spuId': '$spuId', 'userId': '', 'areaId': '', 'stationId': ''},
    );
    return ProductDetail.fromJson(asMap(data));
  }

  Future<List<Sku>> skus(
    int spuId, {
    int stationId = 0,
    int deliveryType = 1,
  }) async {
    final data = await api.get(
      '/mall_product/ma/spu/sku_list',
      query: {
        'spuId': '$spuId',
        'deliveryType': '$deliveryType',
        if (stationId > 0) 'stationId': '$stationId',
      },
    );
    return asList(data).map((e) => Sku.fromJson(asMap(e))).toList();
  }

  Future<LoginResult> login(String mobile, String password) async {
    final encrypted = _encryptLoginPassword(password);
    final data = await api.post('/mall_auth/ua/login', {
      'sysType': 0,
      'socialType': 6,
      'tempUid': '',
      'userName': mobile,
      'appBrand': AppConfig.brandName,
      'osName': 'Android',
      'loginStatus': 2,
      'passWord': encrypted,
    });
    return LoginResult.fromJson(asMap(data));
  }

  Future<void> sendLoginCode(String mobile) async {
    await api.sendVoid(
      '/mall_biz/ua/sms/verification_code/login_wtocode',
      method: 'PUT',
      body: {'mobile': mobile},
    );
  }

  Future<LoginResult> loginWithCode(String mobile, String code) async {
    final data = await api.post('/mall_auth/ua/login_with_code', {
      'sysType': 0,
      'socialType': 6,
      'tempUid': '',
      'userName': mobile,
      'appBrand': AppConfig.brandName,
      'osName': 'Android',
      'loginStatus': 1,
      'mobile': mobile,
      'validCode': code,
    });
    return LoginResult.fromJson(asMap(data));
  }

  Future<String> checkUpdatePasswordCode(String mobile, String code) async {
    final data = await api.put(
      '/mall_biz/ua/sms/verification_code/check_update_pwd',
      body: {'mobile': mobile, 'validCode': code},
    );
    return asString(data);
  }

  Future<void> resetPassword(
    String mobile,
    String password,
    String smsFlag,
  ) async {
    await api.sendVoid(
      '/mall_auth/ua/forget_password',
      method: 'PUT',
      body: {
        'checkUpdatePwdSmsFlag': smsFlag,
        'mobile': mobile,
        'newPassword': _encryptLoginPassword(password),
        'sysType': 0,
      },
    );
  }

  Future<UserProfile> userInfo({bool fresh = false}) async {
    final data = await api.get(
      '/mall_user/user/ma/user_detail_info',
      query: {
        'version': AppVersion.value,
        'osname': 'Android',
        if (fresh) 't': '${DateTime.now().millisecondsSinceEpoch}',
      },
    );
    return UserProfile.fromJson(asMap(data));
  }

  Future<void> destroyUser({bool force = false}) async {
    await api.sendVoid(
      '/mall_user/user/destroy_user',
      method: 'GET',
      query: {'forceDestroy': force ? 'true' : 'false'},
    );
  }

  Future<List<Address>> addresses() async {
    final data = await api.get('/mall_user/user_addr/list');
    final list = asList(data).map((e) => Address.fromJson(asMap(e))).toList()
      ..sort((a, b) => (a.isDefault ? 0 : 1).compareTo(b.isDefault ? 0 : 1));
    return list;
  }

  Future<void> saveAddress(Address address, {int? id}) async {
    final body = {
      'addrId': id ?? address.id ?? 0,
      'consignee': address.consignee ?? '',
      'mobile': address.mobile ?? '',
      'province': address.province ?? '',
      'provinceId': address.provinceId ?? 0,
      'city': address.city ?? '',
      'cityId': address.cityId ?? 0,
      'area': address.area ?? '',
      'areaId': address.areaId ?? 0,
      'addr': address.addr ?? '',
      'lat': address.lat ?? 0,
      'lng': address.lng ?? 0,
      'isDefault': address.isDefault ? 1 : 0,
    };
    if (id == null || id == 0) {
      await api.sendVoid('/mall_user/user_addr', method: 'POST', body: body);
    } else {
      await api.sendVoid(
        '/mall_user/user_addr',
        method: 'PUT',
        query: {'addrId': '$id'},
        body: body,
      );
    }
  }

  Future<void> deleteAddress(int id) async {
    await api.sendVoid(
      '/mall_user/user_addr',
      method: 'DELETE',
      query: {'addrId': '$id'},
    );
  }

  Future<List<AdministrativeRegion>> regionTree() async {
    final data = await api.get('/mall_order/area/list');
    return asList(data)
        .map((e) => AdministrativeRegion.fromJson(asMap(e)))
        .where((e) => e.id > 0)
        .toList();
  }

  Future<CartData> cart() async {
    final data = await api.get(
      '/mall_product/shop_cart/info',
      query: const {'type': '0'},
    );
    return CartData.fromJson(asMap(data));
  }

  Future<void> addCart({
    required int spuId,
    required int skuId,
    required int count,
    int deliveryType = 1,
  }) async {
    await api.sendVoid(
      '/mall_product/shop_cart/change_item',
      body: {
        'spuId': spuId,
        'skuId': skuId,
        'count': count,
        'deliveryType': deliveryType,
        'oldSkuId': '',
        'stationId': 0,
      },
    );
  }

  Future<void> changeCartCount(CartProduct product, int delta) async {
    final body = <String, dynamic>{
      'count': delta,
      'shopCartItemId': product.cartItemId,
      'skuId': product.skuId,
      'spuId': product.spuId,
    };
    if (product.stationId > 0) {
      body['stationId'] = product.stationId;
      body['deliveryType'] = product.deliveryType;
    }
    await api.sendVoid('/mall_product/shop_cart/change_item', body: body);
  }

  Future<void> checkCartItems(List<CartProduct> products, bool checked) async {
    await api.sendVoid(
      '/mall_product/shop_cart/check_items',
      body: products
          .map(
            (e) => {
              'isChecked': checked ? 1 : 0,
              'shopCartItemId': e.cartItemId,
            },
          )
          .toList(),
    );
  }

  Future<void> removeCartItem(CartProduct product) async {
    await api.sendVoid(
      '/mall_product/shop_cart/delete_item',
      method: 'PUT',
      body: [product.cartItemId],
    );
  }

  Future<List<String>> submitOrder({
    required String remarks,
    required List<OrderDelivery> deliveries,
    String? pickupName,
    String? pickupMobile,
  }) async {
    final pickup = <String, dynamic>{};
    if (deliveries.any((e) => e.deliveryType == 2)) {
      pickup['stationUserName'] = pickupName ?? '';
      pickup['stationUserMobile'] = pickupMobile ?? '';
    }
    final data = await api.post('/mall_order/order/submit', {
      'orderSelfStationDto': pickup,
      'orderShopParam': deliveries
          .map(
            (e) => {
              'remarks': remarks,
              'shopId': e.shopId ?? 0,
              'stationId': e.stationId ?? 0,
            },
          )
          .toList(),
      'orderInvoiceList': null,
      'virtualRemarkList': <dynamic>[],
    });
    if (data is List) return data.map((e) => '$e').toList();
    if (data is String && data.isNotEmpty) return [data];
    throw const ApiException(message: '下单返回格式异常');
  }

  Future<Map<String, dynamic>> orderConfirm(
    Address address,
    List<OrderDelivery> deliveries,
  ) async {
    final data = await api.post('/mall_order/order/confirm', {
      'behalfCode': '',
      'addrId': address.id ?? 0,
      'dvyTypes': deliveries
          .map(
            (e) => {
              'shopId': e.shopId ?? 0,
              'stationId': e.stationId ?? 0,
              'dvyType': e.deliveryType ?? 1,
              'lat': (e.deliveryType == 2 || e.deliveryType == 4)
                  ? (address.lat ?? 0)
                  : 0,
              'lng': (e.deliveryType == 2 || e.deliveryType == 4)
                  ? (address.lng ?? 0)
                  : 0,
            },
          )
          .toList(),
      'couponParam': <dynamic>[],
      'userChangeCoupon': 0,
      'isScorePay': 0,
      'userUseScore': 0,
    });
    return asMap(data);
  }

  Future<bool> isCollected(int spuId) async {
    final data = await api.get(
      '/mall_product/spu_collection/ma/is_collection',
      query: {'spuId': '$spuId'},
    );
    return asBool(data);
  }

  Future<bool> toggleCollection(int spuId) async {
    final data = await api.post('/mall_product/spu_collection/add_or_cancel', {
      'spuId': spuId,
      'operate': 1,
    });
    return asBool(data);
  }

  Future<void> uncollect(int spuId) async {
    await api.sendVoid(
      '/mall_product/spu_collection/add_or_cancel',
      body: {'spuId': spuId, 'operate': 2},
    );
  }

  Future<List<FavoriteItem>> favorites() async {
    final data = await api.get(
      '/mall_product/spu_collection/page',
      query: const {'pageNum': '1', 'pageSize': '50', 'needActivity': '1'},
    );
    return asList(asMap(data)['list'])
        .map((e) => FavoriteItem.fromJson(asMap(e)))
        .toList();
  }

  Future<List<OrderItem>> orders({int? status}) async {
    final data = await api.get(
      '/mall_order/my_order/search_order',
      query: {
        'status': status == null ? '' : '$status',
        'pageNum': '1',
        'pageSize': '30',
        'spuName': '',
      },
    );
    return asList(asMap(data)['list'])
        .map((e) => OrderItem.fromJson(asMap(e)))
        .toList();
  }

  Future<OrderDetail> orderDetail(int id) async {
    final data = await api.get(
      '/mall_order/my_order/order_detail',
      query: {'orderId': '$id'},
    );
    return OrderDetail.fromJson(asMap(data), fallbackId: id);
  }

  Future<void> cancelOrder(int id) async {
    await api.sendVoid('/mall_order/my_order/cancel/$id', method: 'PUT');
  }

  Future<void> confirmReceipt(int id) async {
    await api.sendVoid('/mall_order/my_order/receipt/$id', method: 'PUT');
  }

  Future<List<NotificationItem>> notifications() async {
    final data = await api.get(
      '/mall_biz/notify_log/unread_count_list',
      query: const {'pageNum': '1', 'pageSize': '50'},
    );
    return asList(asMap(data)['list'])
        .map((e) => NotificationItem.fromJson(asMap(e)))
        .toList();
  }

  Future<List<RefundItem>> refunds() async {
    final data = await api.get(
      '/mall_order/order_refund/user_page',
      query: const {'pageNum': '1', 'pageSize': '50', 'refundId': ''},
    );
    return asList(asMap(data)['list'])
        .map((e) => RefundItem.fromJson(asMap(e)))
        .toList();
  }

  Future<RefundDetail> refundDetail(int id) async {
    final data = await api.get(
      '/mall_order/order_refund/info',
      query: {'refundId': '$id'},
    );
    return RefundDetail.fromJson(asMap(data));
  }

  Future<void> cancelRefund(int id) async {
    await api.sendVoid(
      '/mall_order/order_refund/cancel',
      method: 'PUT',
      body: id,
    );
  }

  Future<void> applyRefund({
    required int orderId,
    required int orderItemId,
    required double amount,
    required int count,
    required int reason,
    required String description,
    required String mobile,
    required bool received,
    required int applyType,
  }) async {
    await api.sendVoid(
      '/mall_order/order_refund/apply',
      body: {
        'applyType': applyType,
        'buyerDesc': description,
        'buyerMobile': mobile,
        'buyerReason': reason,
        'imgUrls': '',
        'orderId': orderId,
        'orderItemId': orderItemId,
        'received': received ? 1 : 0,
        'refundAmount': amount,
        'refundCount': count,
        'refundType': 2,
        'giveawayItemIds': <dynamic>[],
      },
    );
  }

  Future<String> payOrder(List<String> ids) {
    return api.postRawString('/mall_payment/pay/order', {
      'payType': 2,
      'orderIds': ids,
      'returnUrl': 'hlgandroid://pay/result',
      'systemType': 2,
      'systemModel': 5,
    });
  }

  Future<bool> isPaid(String orderIds) async {
    final data = await api.get('/mall_payment/pay/is_pay/0/$orderIds/0');
    return asInt(asMap(data)['orderStatus']) == 4;
  }

  Future<String> legalDocument(String key) async {
    final data = await api.get(
      '/mall_admin/ua/app/sys_config/get/value/config/$key',
      authenticated: false,
    );
    return asString(data);
  }

  Future<dynamic> appConfig() {
    return api.get(
      '/mall_admin/ua/app/sys_config/get/value/config/'
      '${Uri.encodeComponent(AppConfig.agreementConfigKey)}',
      authenticated: false,
    );
  }

  Future<void> updateUserInfo({String? nickName, String? pic}) async {
    await api.sendVoid(
      '/mall_user/user/set_user_info',
      method: 'PUT',
      body: {'nickName': ?nickName, 'pic': ?pic},
    );
  }

  Future<String> uploadAvatar(List<int> bytes, String fileName) async {
    final data = await api.get(
      '/mall_biz/ua/oss/get_batch_pre_sign_url',
      query: {'fileNames': fileName},
    );
    final first = asMap(asList(data).firstOrNull);
    final url = asNullableString(first['preSignUrl']);
    if (url == null) throw const ApiException(message: '获取上传地址失败');
    await api.uploadBinary(Uri.parse(url), bytes);
    final dir = asString(first['dir']).replaceAll(RegExp(r'^/+|/+$'), '');
    final name = asString(
      first['fileName'],
      fileName,
    ).replaceAll(RegExp(r'^/+|/+$'), '');
    if (name.isEmpty) throw const ApiException(message: '服务器未返回上传文件名');
    return '/${[dir, name].where((e) => e.isNotEmpty).join('/')}';
  }

  Future<BorrowCopy> borrowCopy() async {
    final data = await api.get(
      '/mall_admin/ua/app/sys_config/get/value/config/'
      '${Uri.encodeComponent(AppConfig.borrowCopyConfigKey)}',
    );
    return BorrowCopy.parse(data);
  }

  Future<List<BorrowVerificationStep>> borrowVerification() async {
    final data = await api.get('/mall-connect/kyc/enterDataSortList');
    return asList(data)
        .map((e) => BorrowVerificationStep.fromJson(asMap(e)))
        .toList();
  }

  Future<Uri?> borrowAgreementUri() async {
    final result = await borrowServiceResult();
    return result.uri;
  }

  Future<({dynamic raw, Uri? uri})> borrowServiceResult() async {
    final raw = await api.get('/mall-connect/goods/self/goods/getUrl');
    if (_extractRedirectMethod(raw) == 'shop') {
      return (
        raw: raw,
        uri: WebUrl.tryParseHttp(_extractBorrowServiceUrl(raw)),
      );
    }
    final h5DownloadUrl = await _systemH5DownloadUrl();
    return (
      raw: raw,
      uri: borrowServiceUriFromResponse(
        raw,
        preferredUrl: h5DownloadUrl,
        allowResponseUrl: false,
      ),
    );
  }

  String? _extractRedirectMethod(dynamic data, [int depth = 0]) {
    if (data == null || depth > 8) return null;
    if (data is String) {
      try {
        return _extractRedirectMethod(jsonDecode(data), depth + 1);
      } catch (_) {
        return null;
      }
    }
    if (data is! Map) return null;
    final payload = asMap(data);
    final direct = asNullableString(payload['redirectMethod']);
    if (direct != null) return direct;
    for (final key in const ['data', 'result', 'value']) {
      final nested = _extractRedirectMethod(payload[key], depth + 1);
      if (nested != null) return nested;
    }
    return null;
  }

  Future<String?> _systemH5DownloadUrl() async {
    try {
      final raw = await appConfig();
      return asNullableString(_decodeConfigPayload(raw)['h5DownloadUrl']);
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic> _decodeConfigPayload(dynamic raw, [int depth = 0]) {
    if (raw == null || depth > 8) return const {};
    if (raw is String) {
      try {
        return _decodeConfigPayload(jsonDecode(raw), depth + 1);
      } catch (_) {
        return const {};
      }
    }
    if (raw is! Map) return const {};
    final payload = asMap(raw);
    if (payload.containsKey('h5DownloadUrl')) return payload;
    for (final key in const [
      'data',
      'paramValue',
      'config',
      'value',
      'result',
    ]) {
      if (payload[key] == null) continue;
      final nested = _decodeConfigPayload(payload[key], depth + 1);
      if (nested.isNotEmpty) return nested;
    }
    return payload;
  }

  Future<bool> getOtherContactStored() async {
    final data = await api.get('/mall-connect/kyc/get_user_own_other_contact');
    if (data is Map) {
      final payload = asMap(data);
      for (final key in const [
        'value',
        'result',
        'stored',
        'otherContact',
        'flag',
      ]) {
        if (payload.containsKey(key)) return asBool(payload[key]);
      }
    }
    return asBool(data);
  }

  Future<void> uploadOtherContacts({
    required int userId,
    required List<Map<String, String>> contacts,
  }) async {
    await api.sendVoid(
      '/mall-connect/kyc/set_other_contact',
      body: {'userId': userId, 'otherContact': jsonEncode(contacts)},
    );
  }

  Uri? borrowServiceUriFromResponse(
    dynamic data, {
    String? preferredUrl,
    bool allowResponseUrl = true,
  }) {
    final raw =
        preferredUrl != null && WebUrl.tryParseHttp(preferredUrl) != null
        ? preferredUrl
        : allowResponseUrl
        ? _extractBorrowServiceUrl(data)
        : null;
    if (raw == null) return null;
    final uri = WebUrl.tryParseHttp(raw);
    if (uri == null) return null;
    final query = Map<String, String>.from(uri.queryParameters);
    query['appName'] = AppConfig.brandName;
    query['statusHeight'] = '0';
    if (ApiClient.token?.isNotEmpty == true) {
      query.putIfAbsent('token', () => ApiClient.token!);
    }
    return uri.replace(queryParameters: query);
  }

  String? _extractBorrowServiceUrl(dynamic data) {
    if (data == null) return null;
    if (data is String) {
      final text = data.trim();
      if (text.isEmpty) return null;
      if (WebUrl.tryParseHttp(text) != null) return text;
      try {
        return _extractBorrowServiceUrl(jsonDecode(text));
      } catch (_) {
        return null;
      }
    }
    if (data is Map) {
      final payload = asMap(data);
      for (final key in const [
        'h5DownloadUrl',
        'url',
        'link',
        'jumpUrl',
        'goodsUrl',
      ]) {
        final value = asNullableString(payload[key]);
        if (value != null) return value;
      }
      for (final key in const ['data', 'value', 'result']) {
        final nested = _extractBorrowServiceUrl(payload[key]);
        if (nested != null) return nested;
      }
    }
    return null;
  }

  String _encryptLoginPassword(String password) {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final key = Key.fromUtf8('-mall--password-');
    final encrypter = Encrypter(AES(key, mode: AESMode.ecb));
    return encrypter.encrypt('$timestamp$password').base64;
  }
}

extension<T> on List<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
