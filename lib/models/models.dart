import 'dart:convert';

import '../core/app_config.dart';
import '../core/json_utils.dart';
import '../core/payment_countdown.dart';

class Category {
  const Category({
    required this.id,
    required this.name,
    this.parentId,
    this.status = 1,
  });

  factory Category.fromJson(Map<String, dynamic> json) => Category(
    id: asInt(json['categoryId']),
    name: asString(json['name'], '未命名分类'),
    parentId: asInt(json['parentId']),
    status: asInt(json['status'], 1),
  );

  final int id;
  final String name;
  final int? parentId;
  final int status;
  bool get enabled => status == 1;
}

class Spu {
  const Spu({
    required this.id,
    required this.name,
    this.sellingPoint,
    this.shopId,
    this.shopName,
    this.categoryId,
    this.priceFee,
    this.marketPriceFee,
    this.hasStock,
    this.stock,
    this.saleNum = 0,
    this.mainImgUrl,
  });

  factory Spu.fromJson(Map<String, dynamic> json) => Spu(
    id: asInt(json['spuId']),
    name: asString(json['spuName'], '商品'),
    sellingPoint: asNullableString(json['sellingPoint']),
    shopId: asInt(json['shopId']),
    shopName: asNullableString(json['shopName']),
    categoryId: json['categoryId'] == null ? null : asInt(json['categoryId']),
    priceFee: json['priceFee'] == null ? null : asInt(json['priceFee']),
    marketPriceFee: json['marketPriceFee'] == null
        ? null
        : asInt(json['marketPriceFee']),
    hasStock: json['hasStock'] == null ? null : asBool(json['hasStock']),
    stock: json['stock'] == null ? null : asInt(json['stock']),
    saleNum: asInt(json['saleNum']),
    mainImgUrl: asNullableString(json['mainImgUrl']),
  );

  final int id;
  final String name;
  final String? sellingPoint;
  final int? shopId;
  final String? shopName;
  final int? categoryId;
  final int? priceFee;
  final int? marketPriceFee;
  final bool? hasStock;
  final int? stock;
  final int saleNum;
  final String? mainImgUrl;

  double? get price => priceFee == null ? null : priceFee! / 100;
  double? get marketPrice =>
      marketPriceFee == null ? null : marketPriceFee! / 100;
  String? get image => AppConfig.imageUrl(mainImgUrl);

  bool get available {
    if (hasStock == false) return false;
    if (stock != null) return stock! > 0;
    return hasStock ?? true;
  }
}

class SearchPageData {
  const SearchPageData({
    required this.pages,
    required this.total,
    required this.spus,
  });

  factory SearchPageData.fromJson(Map<String, dynamic> json) {
    final groups = asList(json['list']);
    final products = <Spu>[];
    for (final group in groups) {
      products.addAll(
        asList(asMap(group)['spus']).map((item) => Spu.fromJson(asMap(item))),
      );
    }
    return SearchPageData(
      pages: asInt(json['pages'], 1),
      total: asInt(json['total'], products.length),
      spus: products,
    );
  }

  final int pages;
  final int total;
  final List<Spu> spus;
}

class DeliveryMode {
  const DeliveryMode({
    this.shopDelivery = false,
    this.pickup = false,
    this.cityDelivery = false,
  });

  factory DeliveryMode.fromJson(Map<String, dynamic> json) => DeliveryMode(
    shopDelivery: asBool(json['hasShopDelivery']),
    pickup: asBool(json['hasUserPickUp']),
    cityDelivery: asBool(json['hasCityDelivery']),
  );

  final bool shopDelivery;
  final bool pickup;
  final bool cityDelivery;

  List<String> get titles => [
    if (shopDelivery) '快递配送',
    if (pickup) '到店自提',
    if (cityDelivery) '同城配送',
  ];
}

class Sku {
  const Sku({
    required this.id,
    required this.spuId,
    this.name,
    this.imagePath,
    this.priceFee,
    this.marketPriceFee,
    this.stock,
    this.stocks,
    this.seckillStocks,
    this.supplierStock,
    this.hasStock,
    this.properties,
  });

  factory Sku.fromJson(Map<String, dynamic> json) => Sku(
    id: asInt(json['skuId']),
    spuId: asInt(json['spuId']),
    name: asNullableString(json['skuName']),
    imagePath: asNullableString(json['mainImgUrl'] ?? json['imgUrl']),
    priceFee: json['priceFee'] == null ? null : asInt(json['priceFee']),
    marketPriceFee: json['marketPriceFee'] == null
        ? null
        : asInt(json['marketPriceFee']),
    stock: json['stock'] == null ? null : asInt(json['stock']),
    stocks: json['stocks'] == null ? null : asInt(json['stocks']),
    seckillStocks: json['seckillStocks'] == null
        ? null
        : asInt(json['seckillStocks']),
    supplierStock: json['supplierStock'] == null
        ? null
        : asInt(json['supplierStock']),
    hasStock: json['hasStock'] == null ? null : asBool(json['hasStock']),
    properties: asNullableString(json['properties']),
  );

  final int id;
  final int spuId;
  final String? name;
  final String? imagePath;
  final int? priceFee;
  final int? marketPriceFee;
  final int? stock;
  final int? stocks;
  final int? seckillStocks;
  final int? supplierStock;
  final bool? hasStock;
  final String? properties;

  double? get price => priceFee == null ? null : priceFee! / 100;
  String? get image => AppConfig.imageUrl(imagePath);

  int availableStock({int? supplierDeliveryType}) {
    final values = supplierDeliveryType == 1
        ? [supplierStock, stock, stocks, seckillStocks]
        : [stock, stocks, seckillStocks];
    for (final value in values) {
      if (value != null && value > 0) return value;
    }
    return 0;
  }

  bool available({int? supplierDeliveryType}) =>
      hasStock != false &&
      availableStock(supplierDeliveryType: supplierDeliveryType) > 0;

  String get specText {
    if (name != null && name!.isNotEmpty) return name!;
    final pairs = specPairs;
    if (pairs.isEmpty) return '默认规格';
    return pairs.map((e) => '${e.$1}：${e.$2}').join(' · ');
  }

  List<(String, String)> get specPairs {
    final value = properties;
    if (value == null || value.isEmpty) return const [];
    final result = <(String, String)>[];
    for (final pair in value.split(';')) {
      final parts = pair.split(':');
      if (parts.length >= 2) {
        result.add((parts.first.trim(), parts.sublist(1).join(':').trim()));
      }
    }
    return result;
  }

  Sku merge(Sku fallback) => Sku(
    id: id,
    spuId: spuId == 0 ? fallback.spuId : spuId,
    name: name ?? fallback.name,
    imagePath: imagePath ?? fallback.imagePath,
    priceFee: priceFee ?? fallback.priceFee,
    marketPriceFee: marketPriceFee ?? fallback.marketPriceFee,
    stock: stock ?? fallback.stock,
    stocks: stocks ?? fallback.stocks,
    seckillStocks: seckillStocks ?? fallback.seckillStocks,
    supplierStock: supplierStock ?? fallback.supplierStock,
    hasStock: hasStock ?? fallback.hasStock,
    properties: properties ?? fallback.properties,
  );
}

class ProductDetail {
  const ProductDetail({
    required this.id,
    required this.name,
    required this.skus,
    this.shopId,
    this.sellingPoint,
    this.categoryId,
    this.mainImgUrl,
    this.imgUrls,
    this.priceFee,
    this.marketPriceFee,
    this.detail,
    this.totalStock,
    this.supplierDeliveryType,
    this.delivery,
    this.saleNum = 0,
  });

  factory ProductDetail.fromJson(Map<String, dynamic> json) {
    DeliveryMode? delivery;
    final rawDelivery = json['deliveryMode'];
    try {
      if (rawDelivery is Map) {
        delivery = DeliveryMode.fromJson(asMap(rawDelivery));
      } else if (rawDelivery is String && rawDelivery.trim().isNotEmpty) {
        delivery = DeliveryMode.fromJson(asMap(jsonDecode(rawDelivery)));
      }
    } catch (_) {}

    return ProductDetail(
      id: asInt(json['spuId']),
      name: asString(json['spuName'], '商品详情'),
      shopId: asInt(json['shopId']),
      sellingPoint: asNullableString(json['sellingPoint']),
      categoryId: json['categoryId'] == null ? null : asInt(json['categoryId']),
      mainImgUrl: asNullableString(json['mainImgUrl']),
      imgUrls: asNullableString(json['imgUrls']),
      priceFee: json['priceFee'] == null ? null : asInt(json['priceFee']),
      marketPriceFee: json['marketPriceFee'] == null
          ? null
          : asInt(json['marketPriceFee']),
      detail: asNullableString(json['detail']),
      totalStock: json['totalStock'] == null ? null : asInt(json['totalStock']),
      skus: asList(json['skus']).map((e) => Sku.fromJson(asMap(e))).toList(),
      supplierDeliveryType: json['supplierDeliveryType'] == null
          ? null
          : asInt(json['supplierDeliveryType']),
      delivery: delivery,
      saleNum: asInt(json['saleNum']),
    );
  }

  final int id;
  final String name;
  final int? shopId;
  final String? sellingPoint;
  final int? categoryId;
  final String? mainImgUrl;
  final String? imgUrls;
  final int? priceFee;
  final int? marketPriceFee;
  final String? detail;
  final int? totalStock;
  final List<Sku> skus;
  final int? supplierDeliveryType;
  final DeliveryMode? delivery;
  final int saleNum;

  double? get price => priceFee == null ? null : priceFee! / 100;
  double? get marketPrice =>
      marketPriceFee == null ? null : marketPriceFee! / 100;
  bool get hasDiscount => (marketPriceFee ?? 0) > (priceFee ?? 0);

  List<String> get gallery {
    final values = (imgUrls ?? '')
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .map(AppConfig.imageUrl)
        .whereType<String>()
        .toList();
    if (values.isNotEmpty) return values;
    final main = AppConfig.imageUrl(mainImgUrl);
    return main == null ? const [] : [main];
  }

  List<String> get detailImages =>
      imageSourcesFromHtml(detail ?? '')
          .map(AppConfig.imageUrl)
          .whereType<String>()
          .toList();
  String get detailText => stripHtml(detail ?? '');

  bool get hasAvailableSku => skus.any(
    (sku) => sku.available(supplierDeliveryType: supplierDeliveryType),
  );

  String get stockText {
    if (skus.isEmpty) {
      return (totalStock ?? 0) > 0 ? '${totalStock!}' : '—';
    }
    if (!hasAvailableSku) return '缺货';
    return (totalStock ?? 0) > 0 ? '${totalStock!}' : '有货';
  }

  ProductDetail mergeLiveSkus(List<Sku> live) {
    if (skus.isEmpty) return this;
    return ProductDetail(
      id: id,
      name: name,
      shopId: shopId,
      sellingPoint: sellingPoint,
      categoryId: categoryId,
      mainImgUrl: mainImgUrl,
      imgUrls: imgUrls,
      priceFee: priceFee,
      marketPriceFee: marketPriceFee,
      detail: detail,
      totalStock: totalStock,
      skus: skus.map((base) {
        final match = live.where((item) => item.id == base.id).firstOrNull;
        return match?.merge(base) ?? base;
      }).toList(),
      supplierDeliveryType: supplierDeliveryType,
      delivery: delivery,
      saleNum: saleNum,
    );
  }
}

class Address {
  const Address({
    this.id,
    this.consignee,
    this.mobile,
    this.province,
    this.city,
    this.area,
    this.provinceId,
    this.cityId,
    this.areaId,
    this.addr,
    this.lat,
    this.lng,
    this.isDefault = false,
  });

  factory Address.fromJson(Map<String, dynamic> json) => Address(
    id: asInt(json['addrId']),
    consignee: asNullableString(json['consignee']),
    mobile: asNullableString(json['mobile']),
    province: asNullableString(json['province']),
    city: asNullableString(json['city']),
    area: asNullableString(json['area']),
    provinceId: asInt(json['provinceId']),
    cityId: asInt(json['cityId']),
    areaId: asInt(json['areaId']),
    addr: asNullableString(json['addr']),
    lat: asDouble(json['lat']),
    lng: asDouble(json['lng']),
    isDefault: asBool(json['isDefault']),
  );

  final int? id;
  final String? consignee;
  final String? mobile;
  final String? province;
  final String? city;
  final String? area;
  final int? provinceId;
  final int? cityId;
  final int? areaId;
  final String? addr;
  final double? lat;
  final double? lng;
  final bool isDefault;

  String get fullAddress => [
    province,
    city,
    area,
    addr,
  ].whereType<String>().where((e) => e.isNotEmpty).join(' ');
  bool get hasCoordinate => (lat ?? 0) != 0 && (lng ?? 0) != 0;
}

class AdministrativeRegion {
  const AdministrativeRegion({
    required this.id,
    required this.name,
    this.children = const [],
  });

  factory AdministrativeRegion.fromJson(Map<String, dynamic> json) =>
      AdministrativeRegion(
        id: asInt(json['areaId'] ?? json['code']),
        name: asString(json['areaName'] ?? json['name'], ''),
        children: asList(json['areas'] ?? json['children'])
            .map((e) => AdministrativeRegion.fromJson(asMap(e)))
            .where((e) => e.id > 0 && e.name.isNotEmpty)
            .toList(),
      );

  final int id;
  final String name;
  final List<AdministrativeRegion> children;
}

class UserProfile {
  const UserProfile({
    this.id,
    this.nickName,
    this.mobile,
    this.avatar,
    this.pic,
    this.borrowFlag,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
    id: json['userId'] == null ? null : asInt(json['userId']),
    nickName: asNullableString(json['nickName']),
    mobile: asNullableString(json['userMobile'] ?? json['mobile']),
    avatar: asNullableString(json['avatar']),
    pic: asNullableString(json['pic']),
    borrowFlag: json['borrowFlag'] == null ? null : asInt(json['borrowFlag']),
  );

  final int? id;
  final String? nickName;
  final String? mobile;
  final String? avatar;
  final String? pic;
  final int? borrowFlag;

  Map<String, dynamic> toJson() => {
    'userId': id,
    'nickName': nickName,
    'mobile': mobile,
    'avatar': avatar,
    'pic': pic,
    'borrowFlag': borrowFlag,
  };

  String get displayName {
    if (nickName?.isNotEmpty == true) return nickName!;
    if (mobile?.length == 11) {
      return '${mobile!.substring(0, 3)}****${mobile!.substring(7)}';
    }
    return '小花心选用户';
  }

  String? get avatarPath => pic?.isNotEmpty == true
      ? pic
      : avatar?.isNotEmpty == true
      ? avatar
      : null;

  UserProfile patched({String? nickName, String? pic}) => UserProfile(
    id: id,
    nickName: nickName ?? this.nickName,
    mobile: mobile,
    avatar: avatar,
    pic: pic ?? this.pic,
    borrowFlag: borrowFlag,
  );
}

class LoginResult {
  const LoginResult({this.accessToken, this.refreshToken, this.tokenAccess});

  factory LoginResult.fromJson(Map<String, dynamic> json) {
    final tokenInfo = asMap(json['tokenInfo']);
    return LoginResult(
      accessToken: asNullableString(json['accessToken']),
      refreshToken: asNullableString(json['refreshToken']),
      tokenAccess: asNullableString(tokenInfo['accessToken']),
    );
  }

  final String? accessToken;
  final String? refreshToken;
  final String? tokenAccess;
  String? get token => tokenAccess ?? accessToken;
}

class CartProduct {
  const CartProduct({
    required this.cartItemId,
    required this.spuId,
    required this.skuId,
    required this.name,
    required this.skuName,
    required this.imagePath,
    required this.count,
    required this.checked,
    required this.disabled,
    required this.priceFee,
    required this.shopId,
    required this.deliveryType,
    required this.stationId,
    this.sameCityDelivery = false,
    this.mold = 0,
  });

  factory CartProduct.fromJson(Map<String, dynamic> json) {
    final station = asMap(json['stationSearchVO']);
    final deliveryMode = asMap(
      asInt(json['mold']) == 2
          ? json['comboDeliveryModeBO'] ?? json['deliveryModeBO']
          : json['deliveryModeBO'],
    );
    return CartProduct(
      cartItemId: asInt(json['cartItemId']),
      spuId: asInt(json['spuId']),
      skuId: asInt(json['skuId']),
      name: asString(json['spuName'], '商品'),
      skuName: asString(json['skuName'], '默认规格'),
      imagePath: asNullableString(json['imgUrl']),
      count: asInt(json['count'], 1),
      checked: asBool(json['isChecked'] ?? json['checked']),
      disabled: asBool(json['prodDisabled']),
      priceFee: asInt(json['skuPriceFee']),
      shopId: asInt(json['shopId']),
      deliveryType: asInt(json['deliveryType'], 1),
      stationId: asInt(json['stationId'] ?? station['stationId']),
      sameCityDelivery:
          asBool(station['sameCityDelivery']) ||
          asBool(deliveryMode['hasCityDelivery']),
      mold: asInt(json['mold']),
    );
  }

  final int cartItemId;
  final int spuId;
  final int skuId;
  final String name;
  final String skuName;
  final String? imagePath;
  final int count;
  final bool checked;
  final bool disabled;
  final int priceFee;
  final int shopId;
  final int deliveryType;
  final int stationId;
  final bool sameCityDelivery;
  final int mold;

  String? get image => AppConfig.imageUrl(imagePath);
  double get price => priceFee / 100;
  double get total => price * (count < 1 ? 1 : count);
  int get quantity => count < 1 ? 1 : count;

  CartProduct copyWith({int? count, bool? checked}) => CartProduct(
    cartItemId: cartItemId,
    spuId: spuId,
    skuId: skuId,
    name: name,
    skuName: skuName,
    imagePath: imagePath,
    count: count ?? this.count,
    checked: checked ?? this.checked,
    disabled: disabled,
    priceFee: priceFee,
    shopId: shopId,
    deliveryType: deliveryType,
    stationId: stationId,
    sameCityDelivery: sameCityDelivery,
    mold: mold,
  );
}

class CartShop {
  const CartShop({
    required this.id,
    required this.name,
    required this.stationId,
    required this.products,
  });

  factory CartShop.fromJson(Map<String, dynamic> json) {
    final station = asMap(json['stationSearchVO']);
    final groups = asList(json['shopCartItemDiscounts']);
    final products = <CartProduct>[];
    for (final group in groups) {
      products.addAll(
        asList(asMap(group)['shopCartItems']).map((e) {
          final map = asMap(e);
          map['shopId'] = map['shopId'] ?? json['shopId'];
          map['stationId'] =
              map['stationId'] ?? json['stationId'] ?? station['stationId'];
          if (map['stationSearchVO'] == null && station.isNotEmpty) {
            map['stationSearchVO'] = station;
          }
          return CartProduct.fromJson(map);
        }),
      );
    }
    return CartShop(
      id: asInt(json['shopId']),
      name: asString(json['shopName'], '小花心选'),
      stationId: asInt(json['stationId'] ?? station['stationId']),
      products: products,
    );
  }

  final int id;
  final String name;
  final int stationId;
  final List<CartProduct> products;
}

class CartData {
  const CartData({required this.shops});

  factory CartData.fromJson(Map<String, dynamic> json) => CartData(
    shops: asList(json['shopCarts'])
        .map((e) => CartShop.fromJson(asMap(e)))
        .toList(),
  );

  final List<CartShop> shops;
  List<CartProduct> get products =>
      shops.expand((shop) => shop.products).toList();
}

class OrderDelivery {
  const OrderDelivery({this.shopId, this.stationId, this.deliveryType});

  factory OrderDelivery.fromJson(Map<String, dynamic> json) => OrderDelivery(
    shopId: asInt(json['shopId']),
    stationId: asInt(json['stationId']),
    deliveryType: asInt(json['dvyType'], 1),
  );

  final int? shopId;
  final int? stationId;
  final int? deliveryType;
}

class OrderProduct {
  const OrderProduct({
    required this.id,
    this.spuId,
    this.name,
    this.skuName,
    this.pic,
    this.count = 0,
    this.priceFee,
    this.refundStatus = 0,
  });

  factory OrderProduct.fromJson(Map<String, dynamic> json) => OrderProduct(
    id: asInt(json['orderItemId']),
    spuId: asInt(json['spuId']),
    name: asNullableString(json['spuName']),
    skuName: asNullableString(json['skuName']),
    pic: asNullableString(json['pic']),
    count: asInt(json['count']),
    priceFee: json['price'] == null ? null : asInt(json['price']),
    refundStatus: asInt(json['refundStatus']),
  );

  final int id;
  final int? spuId;
  final String? name;
  final String? skuName;
  final String? pic;
  final int count;
  final int? priceFee;
  final int refundStatus;
  String get image => AppConfig.imageUrl(pic) ?? '';
  String get spec => skuName?.isNotEmpty == true ? skuName! : '默认规格';
  double get price => (priceFee ?? 0) / 100;
}

class OrderItem {
  const OrderItem({
    required this.id,
    required this.status,
    required this.amountFee,
    required this.products,
    this.shopName,
    this.deliveryType = 1,
    this.createTime,
  });

  factory OrderItem.fromJson(Map<String, dynamic> json) => OrderItem(
    id: asInt(json['orderId']),
    status: asInt(json['status']),
    amountFee: asInt(json['actualTotal']),
    shopName: asNullableString(json['shopName']),
    deliveryType: asInt(json['deliveryType']),
    createTime: asNullableString(json['createTime']),
    products: asList(json['orderItems'])
        .map((e) => OrderProduct.fromJson(asMap(e)))
        .toList(),
  );

  final int id;
  final int status;
  final int amountFee;
  final String? shopName;
  final int deliveryType;
  final String? createTime;
  final List<OrderProduct> products;
  double get amount => amountFee / 100;
  int get itemCount => products.fold(0, (sum, item) => sum + item.count);
  DateTime? get paymentDeadline =>
      resolvePaymentDeadline(status: status, createTime: createTime);

  String get statusText {
    switch (status) {
      case 1:
        return '待付款';
      case 2:
        return '待发货';
      case 3:
        return '待收货';
      case 5:
        return '已完成';
      case 6:
        return '已取消';
      default:
        return '处理中';
    }
  }
}

class OrderAddress {
  const OrderAddress({
    this.consignee,
    this.mobile,
    this.province,
    this.city,
    this.area,
    this.addr,
  });

  factory OrderAddress.fromJson(Map<String, dynamic> json) => OrderAddress(
    consignee: asNullableString(json['consignee']),
    mobile: asNullableString(json['mobile']),
    province: asNullableString(json['province']),
    city: asNullableString(json['city']),
    area: asNullableString(json['area']),
    addr: asNullableString(json['addr']),
  );

  final String? consignee;
  final String? mobile;
  final String? province;
  final String? city;
  final String? area;
  final String? addr;
  String get full => [
    province,
    city,
    area,
    addr,
  ].whereType<String>().where((e) => e.isNotEmpty).join();
}

class OrderDetail {
  const OrderDetail({
    required this.id,
    required this.status,
    required this.actualFee,
    required this.totalFee,
    required this.freightFee,
    required this.products,
    this.createTime,
    this.autoCancelTime,
    this.remarks,
    this.shopName,
    this.deliveryType = 1,
    this.address,
    this.canRefund = false,
    this.payType,
  });

  factory OrderDetail.fromJson(Map<String, dynamic> json, {int? fallbackId}) {
    final orderItems = asList(json['orderItems']);
    final firstItem = orderItems.isEmpty ? const {} : asMap(orderItems.first);
    final topLevelId = asInt(json['orderId']);
    final itemId = asInt(firstItem['orderId']);
    final id = topLevelId > 0
        ? topLevelId
        : itemId > 0
        ? itemId
        : fallbackId ?? 0;
    return OrderDetail(
      id: id,
      status: asInt(json['status']),
      actualFee: asInt(json['actualTotal']),
      totalFee: asInt(json['total']),
      freightFee: asInt(json['transfee']),
      createTime: asNullableString(json['createTime']),
      autoCancelTime: asNullableString(json['autoCancelTime']),
      remarks: asNullableString(json['remarks']),
      shopName: asNullableString(json['shopName']),
      deliveryType: asInt(json['deliveryType']),
      address: json['orderAddr'] == null
          ? null
          : OrderAddress.fromJson(asMap(json['orderAddr'])),
      products: orderItems.map((e) => OrderProduct.fromJson(asMap(e))).toList(),
      canRefund: asBool(json['canRefund']),
      payType: json['payType'] == null ? null : asInt(json['payType']),
    );
  }

  final int id;
  final int status;
  final int actualFee;
  final int totalFee;
  final int freightFee;
  final String? createTime;
  final String? autoCancelTime;
  final String? remarks;
  final String? shopName;
  final int deliveryType;
  final OrderAddress? address;
  final List<OrderProduct> products;
  final bool canRefund;
  final int? payType;

  double get total => actualFee / 100;
  double get goodsTotal => totalFee / 100;
  double get freight => freightFee / 100;
  bool get canCancel => status == 1;
  bool get canConfirm => status == 3;
  String get statusText {
    switch (status) {
      case 1:
        return '待付款';
      case 2:
        return '待发货';
      case 3:
        return '待收货';
      case 5:
        return '已完成';
      case 6:
        return '已取消';
      default:
        return '处理中';
    }
  }

  DateTime? get autoCancelDate {
    return parsePaymentTime(autoCancelTime);
  }

  DateTime? get paymentDeadline => resolvePaymentDeadline(
    status: status,
    createTime: createTime,
    autoCancelTime: autoCancelTime,
  );
}

class FavoriteItem {
  const FavoriteItem({
    required this.id,
    required this.name,
    this.imagePath,
    this.priceFee = 0,
    this.sellingPoint,
  });

  factory FavoriteItem.fromJson(Map<String, dynamic> json) => FavoriteItem(
    id: asInt(json['spuId']),
    name: asString(json['spuName'], '商品'),
    imagePath: asNullableString(json['mainImgUrl']),
    priceFee: asInt(json['priceFee']),
    sellingPoint: asNullableString(json['sellingPoint']),
  );

  final int id;
  final String name;
  final String? imagePath;
  final int priceFee;
  final String? sellingPoint;
  String? get image => AppConfig.imageUrl(imagePath);
  double get price => priceFee / 100;
  Spu get asSpu => Spu(
    id: id,
    name: name,
    mainImgUrl: imagePath,
    priceFee: priceFee,
    sellingPoint: sellingPoint,
  );
}

class NotificationItem {
  const NotificationItem({
    required this.id,
    required this.title,
    required this.content,
    this.time,
  });

  factory NotificationItem.fromJson(Map<String, dynamic> json) =>
      NotificationItem(
        id: asString(json['id'] ?? json['notifyId'] ?? json['messageId']),
        title: asString(json['title'] ?? json['notifyTitle'], '系统消息'),
        content: asString(json['content'] ?? json['message'], '您有一条新的订单或售后提醒。'),
        time: asNullableString(json['createTime'] ?? json['timeStr']),
      );

  final String id;
  final String title;
  final String content;
  final String? time;
}

class RefundOrderProduct {
  const RefundOrderProduct({
    required this.id,
    this.name,
    this.skuName,
    this.pic,
    this.count = 0,
  });

  factory RefundOrderProduct.fromJson(Map<String, dynamic> json) =>
      RefundOrderProduct(
        id: asInt(json['orderItemId']),
        name: asNullableString(json['spuName']),
        skuName: asNullableString(json['skuName']),
        pic: asNullableString(json['pic']),
        count: asInt(json['count']),
      );

  final int id;
  final String? name;
  final String? skuName;
  final String? pic;
  final int count;
  String get image => AppConfig.imageUrl(pic) ?? '';
  String get spec => skuName?.isNotEmpty == true ? skuName! : '默认规格';
}

class RefundItem {
  const RefundItem({
    required this.id,
    required this.status,
    required this.count,
    required this.products,
  });

  factory RefundItem.fromJson(Map<String, dynamic> json) => RefundItem(
    id: asInt(json['refundId']),
    status: asInt(json['returnMoneySts']),
    count: asInt(json['refundCount']),
    products: asList(json['orderItems'])
        .map((e) => RefundOrderProduct.fromJson(asMap(e)))
        .toList(),
  );

  final int id;
  final int status;
  final int count;
  final List<RefundOrderProduct> products;
  String get statusText => refundStatusText(status);
}

class RefundDetail {
  const RefundDetail({
    required this.id,
    required this.orderId,
    required this.status,
    required this.amountFee,
    required this.products,
    this.received = false,
    this.applyType = 1,
    this.description,
    this.mobile,
    this.images = const [],
  });

  factory RefundDetail.fromJson(Map<String, dynamic> json) => RefundDetail(
    id: asInt(json['refundId']),
    orderId: asInt(json['orderId']),
    status: asInt(json['returnMoneySts']),
    amountFee: asInt(json['refundAmount']),
    received: asBool(json['isReceived']),
    applyType: asInt(json['applyType'], 1),
    description: asNullableString(json['buyerDesc']),
    mobile: asNullableString(json['buyerMobile']),
    images: (asString(json['imgUrls']))
        .split(',')
        .map((e) => AppConfig.imageUrl(e.trim()))
        .whereType<String>()
        .toList(),
    products: asList(json['orderItems'])
        .map((e) => RefundOrderProduct.fromJson(asMap(e)))
        .toList(),
  );

  final int id;
  final int orderId;
  final int status;
  final int amountFee;
  final bool received;
  final int applyType;
  final String? description;
  final String? mobile;
  final List<String> images;
  final List<RefundOrderProduct> products;
  double get amount => amountFee / 100;
  bool get canCancel => status == 1 || status == 2;
  String get statusText => refundStatusText(status);
}

String refundStatusText(int status) {
  switch (status) {
    case 1:
      return '申请中';
    case 2:
      return '商家处理中';
    case 3:
      return '待商家收货';
    case 4:
      return '商家已收货';
    case 5:
      return '退款成功';
    case -1:
      return '已关闭';
    default:
      return '处理中';
  }
}

class BorrowVerificationStep {
  const BorrowVerificationStep({this.status = ''});
  factory BorrowVerificationStep.fromJson(Map<String, dynamic> json) =>
      BorrowVerificationStep(status: asString(json['authenticationStatus']));
  final String status;
  bool get verified => status == '2';
}

class BorrowStateCopy {
  const BorrowStateCopy({
    required this.amountLabel,
    required this.amountText,
    required this.verificationText,
    required this.ctaText,
    this.quotaAmount,
  });

  static const empty = BorrowStateCopy(
    amountLabel: '',
    amountText: '',
    verificationText: '',
    ctaText: '',
  );

  final String amountLabel;
  final String amountText;
  final String? verificationText;
  final String ctaText;
  final int? quotaAmount;
}

class BorrowCopy {
  const BorrowCopy({
    required this.serviceBadgeText,
    required this.supportingText,
    required this.taglineText,
    required this.currencyUnit,
    required this.legalText,
    required this.reassuranceText,
    required this.unverified,
    required this.loading,
    required this.verified,
  });

  static const fallback = BorrowCopy(
    serviceBadgeText: '心选借款服务',
    supportingText: '安全 · 便捷 · 透明',
    taglineText: '根据账户认证状态展示可用服务',
    currencyUnit: '元',
    legalText: '实际额度及服务内容以审核结果为准',
    reassuranceText: '资料加密保护',
    unverified: BorrowStateCopy(
      amountLabel: '待认证额度',
      amountText: '去认证',
      verificationText: '完成认证后可查看可用额度',
      ctaText: '去认证',
    ),
    loading: BorrowStateCopy(
      amountLabel: '正在核验',
      amountText: '••••',
      verificationText: '正在同步认证状态',
      ctaText: '正在同步',
    ),
    verified: BorrowStateCopy(
      amountLabel: '可用额度',
      amountText: '80,000',
      verificationText: '认证通过',
      ctaText: '查看服务',
      quotaAmount: 80000,
    ),
  );

  final String serviceBadgeText;
  final String supportingText;
  final String taglineText;
  final String currencyUnit;
  final String legalText;
  final String reassuranceText;
  final BorrowStateCopy unverified;
  final BorrowStateCopy loading;
  final BorrowStateCopy verified;

  static BorrowCopy parse(dynamic value) {
    Map<String, dynamic> payload;
    try {
      if (value is Map) {
        payload = asMap(value);
      } else if (value is String) {
        payload = asMap(jsonDecode(value));
      } else {
        return fallback;
      }
    } catch (_) {
      return fallback;
    }
    BorrowStateCopy state(String key, BorrowStateCopy fallbackState) {
      final map = asMap(payload[key]);
      if (map.isEmpty) return fallbackState;
      return BorrowStateCopy(
        amountLabel: asString(map['amountLabel'], fallbackState.amountLabel),
        amountText: asString(map['amountText'], fallbackState.amountText),
        verificationText: asString(
          map['verificationText'],
          fallbackState.verificationText ?? '',
        ),
        ctaText: asString(map['ctaText'], fallbackState.ctaText),
        quotaAmount: map['quotaAmount'] == null
            ? fallbackState.quotaAmount
            : asInt(map['quotaAmount']),
      );
    }

    return BorrowCopy(
      serviceBadgeText: asString(
        payload['serviceBadgeText'],
        fallback.serviceBadgeText,
      ),
      supportingText: asString(
        payload['supportingText'],
        fallback.supportingText,
      ),
      taglineText: asString(payload['taglineText'], fallback.taglineText),
      currencyUnit: asString(payload['currencyUnit'], fallback.currencyUnit),
      legalText: asString(payload['legalText'], fallback.legalText),
      reassuranceText: asString(
        payload['reassuranceText'],
        fallback.reassuranceText,
      ),
      unverified: state('unverified', fallback.unverified),
      loading: state('loading', fallback.loading),
      verified: state('verified', fallback.verified),
    );
  }
}
