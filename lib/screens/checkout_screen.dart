import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../core/json_utils.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../services/mall_api.dart';
import '../stores/cart_store.dart';
import '../widgets/common.dart';
import 'address_picker_screen.dart';
import 'orders_screen.dart';
import 'payment_screen.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});
  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _api = MallApi();
  final _remarks = TextEditingController();
  Address? _selected;
  bool _loading = true;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadAddresses();
  }

  @override
  void dispose() {
    _remarks.dispose();
    super.dispose();
  }

  Future<void> _loadAddresses() async {
    try {
      final addresses = await _api.addresses();
      if (!mounted) return;
      setState(() {
        _selected ??=
            addresses.where((a) => a.isDefault).firstOrNull ??
            addresses.firstOrNull;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  Future<void> _pickAddress() async {
    final result = await Navigator.of(context).push<Address>(
      MaterialPageRoute(
        builder: (_) => AddressPickerScreen(selectedAddressId: _selected?.id),
      ),
    );
    if (result != null && mounted) {
      setState(() => _selected = result);
    } else {
      await _loadAddresses();
    }
  }

  Future<void> _validateStock(CartStore cart) async {
    for (final product in cart.selectedProducts) {
      final delivery = cart.deliveryFor(product);
      final type = delivery?.deliveryType ?? 1;
      final stationId = type == 2 || type == 4 ? (delivery?.stationId ?? 0) : 0;
      final skus = await _api.skus(
        product.spuId,
        stationId: stationId,
        deliveryType: type,
      );
      final sku = skus.where((item) => item.id == product.skuId).firstOrNull;
      if (sku == null) {
        throw const ApiException(message: '商品规格已失效，请重新加入购物车');
      }
      final stock = sku.availableStock();
      if (!sku.available() || stock < product.quantity) {
        throw ApiException(message: '「${product.name}」库存不足，当前仅剩 $stock 件');
      }
    }
  }

  Future<void> _submit(CartStore cart) async {
    final address = _selected;
    if (address == null) {
      setState(() => _error = '请先选择收货地址');
      return;
    }
    final initialDeliveries = cart.selectedDeliveries;
    if (initialDeliveries.isEmpty) {
      setState(() => _error = '未找到可结算的门店');
      return;
    }
    if (initialDeliveries.any((e) => e.deliveryType == 4) &&
        !address.hasCoordinate) {
      setState(() => _error = '同城配送地址缺少定位，请重新在地图上选择地址');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await _validateStock(cart);
      final confirmation = await _api.orderConfirm(address, initialDeliveries);
      final confirmedRaw = asList(confirmation['dvyTypes'])
          .map((e) => OrderDelivery.fromJson(asMap(e)))
          .toList();
      final deliveries = confirmedRaw.isEmpty
          ? initialDeliveries
          : confirmedRaw;
      final ids = await cart.submit(
        remarks: _remarks.text.trim(),
        deliveries: deliveries,
        pickupName: address.consignee,
        pickupMobile: address.mobile,
      );
      if (ids.isEmpty) throw const ApiException(message: '下单失败：未返回订单号');
      var amount = cart.selectedTotal;
      final confirmedFee = asDouble(confirmation['actualTotal']);
      if (confirmedFee > 0) amount = confirmedFee / 100;
      if (!mounted) return;
      final paid = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) =>
              PaymentScreen(orderIds: ids.join(','), amount: amount),
        ),
      );
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => OrdersScreen(
            startsUnpaid: paid != true,
            expectedOrderIds: ids.map(int.tryParse).whereType<int>().toSet(),
          ),
        ),
      );
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartStore>();
    return Scaffold(
      appBar: AppBar(leading: const AppBackButton(), title: const Text('确认订单')),
      body: _loading
          ? const LoadingView(label: '正在获取收货地址')
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                InkWell(
                  onTap: _pickAddress,
                  borderRadius: BorderRadius.circular(14),
                  child: SurfaceCard(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.location_on_rounded,
                          color: AppColors.accent,
                          size: 24,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _selected == null
                              ? const Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '请选择收货地址',
                                      style: TextStyle(
                                        color: AppColors.ink,
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    SizedBox(height: 4),
                                    Text(
                                      '点击选择或新增收货地址',
                                      style: TextStyle(
                                        color: AppColors.ink3,
                                        fontSize: 11.5,
                                      ),
                                    ),
                                  ],
                                )
                              : Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Text(
                                          _selected!.consignee ?? '-',
                                          style: const TextStyle(
                                            color: AppColors.ink,
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          _selected!.mobile ?? '',
                                          style: const TextStyle(
                                            color: AppColors.ink2,
                                            fontSize: 12.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _selected!.fullAddress,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: AppColors.ink3,
                                        fontSize: 11.5,
                                        height: 1.5,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                        const Padding(
                          padding: EdgeInsets.only(top: 4),
                          child: Icon(
                            Icons.chevron_right_rounded,
                            color: Color(0xFFC8C8CE),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SurfaceCard(
                  child: Column(
                    children: [
                      for (
                        var i = 0;
                        i < cart.selectedProducts.length;
                        i++
                      ) ...[
                        _CheckoutItem(product: cart.selectedProducts[i]),
                        if (i < cart.selectedProducts.length - 1)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 4),
                            child: Divider(),
                          ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SurfaceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '订单备注',
                        style: TextStyle(color: AppColors.ink2, fontSize: 12.5),
                      ),
                      const SizedBox(height: 5),
                      TextField(
                        controller: _remarks,
                        minLines: 2,
                        maxLines: 4,
                        decoration: const InputDecoration(
                          hintText: '选填，可备注收货时间等',
                        ),
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.accent.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _error!,
                      style: const TextStyle(
                        color: AppColors.accent,
                        fontSize: 12.5,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                const Text(
                  '提交后生成订单，可在收银台用支付宝完成支付。',
                  style: TextStyle(color: AppColors.ink3, fontSize: 11.5),
                ),
                const SizedBox(height: 80),
              ],
            ),
      bottomNavigationBar: _loading
          ? null
          : SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: AppColors.line)),
                ),
                child: Row(
                  children: [
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '共 ${cart.selectedCount} 件',
                          style: const TextStyle(
                            color: AppColors.ink3,
                            fontSize: 11,
                          ),
                        ),
                        Text(
                          '¥${money(cart.selectedTotal)}',
                          style: const TextStyle(
                            color: AppColors.accent,
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    SizedBox(
                      height: 46,
                      child: FilledButton(
                        onPressed: _submitting ? null : () => _submit(cart),
                        child: _submitting
                            ? const SizedBox.square(
                                dimension: 20,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('提交订单'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _CheckoutItem extends StatelessWidget {
  const _CheckoutItem({required this.product});
  final CartProduct product;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          SizedBox.square(
            dimension: 56,
            child: AppNetworkImage(
              url: product.image,
              borderRadius: BorderRadius.circular(9),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.ink, fontSize: 13.5),
                ),
                const SizedBox(height: 4),
                Text(
                  '${product.skuName} × ${product.quantity}',
                  style: const TextStyle(color: AppColors.ink3, fontSize: 11.5),
                ),
              ],
            ),
          ),
          Text(
            '¥${money(product.total)}',
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

extension<T> on List<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
