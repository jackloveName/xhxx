import 'package:flutter/foundation.dart';

import '../models/models.dart';
import '../services/api_client.dart';
import '../services/mall_api.dart';
import 'session_store.dart';

class CartStore extends ChangeNotifier {
  CartStore({MallApi? api, this._session}) : _api = api ?? MallApi();

  final MallApi _api;
  final SessionStore? _session;
  List<CartShop> _shops = const [];
  bool _loading = false;
  String? _error;

  List<CartShop> get shops => _shops;
  List<CartProduct> get products =>
      _shops.expand((shop) => shop.products).toList();
  bool get loading => _loading;
  String? get error => _error;
  bool get isLoggedIn =>
      _session?.isLoggedIn ?? ApiClient.token?.isNotEmpty == true;
  List<CartProduct> get selectedProducts =>
      products.where((product) => product.checked).toList();
  int get totalQuantity => products.fold(0, (sum, item) => sum + item.quantity);
  int get selectedCount =>
      selectedProducts.fold(0, (sum, item) => sum + item.quantity);
  double get selectedTotal =>
      selectedProducts.fold(0, (sum, item) => sum + item.total);
  bool get allChecked =>
      products.isNotEmpty && products.every((product) => product.checked);

  List<OrderDelivery> get selectedDeliveries {
    final result = <String, OrderDelivery>{};
    for (final product in selectedProducts) {
      final type = product.stationId > 0
          ? (product.sameCityDelivery ? 4 : 2)
          : 1;
      final delivery = OrderDelivery(
        shopId: product.shopId,
        stationId: product.stationId,
        deliveryType: type,
      );
      result['${product.shopId}-${product.stationId}'] = delivery;
    }
    return result.values.toList();
  }

  OrderDelivery? deliveryFor(CartProduct product) {
    final type = product.stationId > 0 ? (product.sameCityDelivery ? 4 : 2) : 1;
    return OrderDelivery(
      shopId: product.shopId,
      stationId: product.stationId,
      deliveryType: type,
    );
  }

  Future<void> load() async {
    if (!isLoggedIn) {
      reset();
      return;
    }
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final data = await _api.cart();
      _shops = data.shops;
      _error = null;
    } catch (error) {
      _error = error.toString();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  void reset() {
    _shops = const [];
    _loading = false;
    _error = null;
    notifyListeners();
  }

  Future<void> add({
    required int spuId,
    required int skuId,
    required int count,
    int deliveryType = 1,
  }) async {
    await _api.addCart(
      spuId: spuId,
      skuId: skuId,
      count: count,
      deliveryType: deliveryType,
    );
    await load();
  }

  Future<String?> changeCount(CartProduct product, int delta) async {
    final nextCount = (product.quantity + delta).clamp(1, 999999);
    if (nextCount == product.quantity) return null;
    final previousShops = _shops;
    _replaceProduct(product.cartItemId, product.copyWith(count: nextCount));
    _error = null;
    notifyListeners();
    try {
      await _api.changeCartCount(product, delta);
      return null;
    } catch (error) {
      _shops = previousShops;
      _error = _message(error);
      notifyListeners();
      return _error;
    }
  }

  Future<String?> toggle(CartProduct product) async {
    final previousShops = _shops;
    _replaceProduct(
      product.cartItemId,
      product.copyWith(checked: !product.checked),
    );
    _error = null;
    notifyListeners();
    try {
      await _api.checkCartItems([product], !product.checked);
      return null;
    } catch (error) {
      _shops = previousShops;
      _error = _message(error);
      notifyListeners();
      return _error;
    }
  }

  Future<String?> toggleAll() async {
    if (products.isEmpty) return null;
    final target = !allChecked;
    final previousShops = _shops;
    for (final product in products) {
      _replaceProduct(product.cartItemId, product.copyWith(checked: target));
    }
    _error = null;
    notifyListeners();
    try {
      await _api.checkCartItems(products, target);
      return null;
    } catch (error) {
      _shops = previousShops;
      _error = _message(error);
      notifyListeners();
      return _error;
    }
  }

  Future<String?> remove(CartProduct product) async {
    final previousShops = _shops;
    _shops = _shops
        .map(
          (shop) => CartShop(
            id: shop.id,
            name: shop.name,
            stationId: shop.stationId,
            products: shop.products
                .where((item) => item.cartItemId != product.cartItemId)
                .toList(),
          ),
        )
        .where((shop) => shop.products.isNotEmpty)
        .toList();
    _error = null;
    notifyListeners();
    try {
      await _api.removeCartItem(product);
      return null;
    } catch (error) {
      _shops = previousShops;
      _error = _message(error);
      notifyListeners();
      return _error;
    }
  }

  void _replaceProduct(int cartItemId, CartProduct replacement) {
    _shops = _shops
        .map(
          (shop) => CartShop(
            id: shop.id,
            name: shop.name,
            stationId: shop.stationId,
            products: shop.products
                .map(
                  (item) => item.cartItemId == cartItemId ? replacement : item,
                )
                .toList(),
          ),
        )
        .toList();
  }

  String _message(Object error) =>
      error is ApiException ? error.message : error.toString();

  Future<List<String>> submit({
    required String remarks,
    required List<OrderDelivery> deliveries,
    String? pickupName,
    String? pickupMobile,
  }) async {
    final ids = await _api.submitOrder(
      remarks: remarks,
      deliveries: deliveries,
      pickupName: pickupName,
      pickupMobile: pickupMobile,
    );
    await load();
    return ids;
  }
}
