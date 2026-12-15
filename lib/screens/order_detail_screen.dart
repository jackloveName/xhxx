import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/json_utils.dart';
import '../core/payment_countdown.dart';
import '../models/models.dart';
import '../services/mall_api.dart';
import '../widgets/common.dart';
import 'payment_screen.dart';
import 'refund_apply_screen.dart';

class OrderDetailScreen extends StatefulWidget {
  const OrderDetailScreen({super.key, required this.orderId});
  final int orderId;

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen>
    with WidgetsBindingObserver {
  final _api = MallApi();
  OrderDetail? _detail;
  bool _loading = true;
  String? _error;
  Timer? _countdownTimer;
  Duration _remaining = Duration.zero;
  bool _cancellingExpired = false;
  int? _autoCancelHandledId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _countdownTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _detail != null) {
      _startCountdown(_detail!);
    }
  }

  Future<void> _load() async {
    _countdownTimer?.cancel();
    _countdownTimer = null;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final detail = await _api.orderDetail(widget.orderId);
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _loading = false;
      });
      _startCountdown(detail);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  void _startCountdown(OrderDetail detail) {
    _countdownTimer?.cancel();
    _countdownTimer = null;
    final deadline = detail.paymentDeadline;
    if (detail.status != 1 || deadline == null) {
      if (mounted) setState(() => _remaining = Duration.zero);
      return;
    }
    _syncCountdown(detail, deadline);
  }

  void _syncCountdown(OrderDetail detail, DateTime deadline) {
    final remaining = paymentRemaining(deadline);
    if (remaining == Duration.zero) {
      _countdownTimer?.cancel();
      _countdownTimer = null;
      if (mounted) setState(() => _remaining = Duration.zero);
      _cancelExpiredOrder(detail);
      return;
    }
    if (!mounted) return;
    setState(() => _remaining = remaining);
    _countdownTimer ??= Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) _syncCountdown(detail, deadline);
    });
  }

  Future<void> _cancelExpiredOrder(OrderDetail detail) async {
    if (_cancellingExpired || _autoCancelHandledId == detail.id) return;
    _autoCancelHandledId = detail.id;
    if (mounted) setState(() => _cancellingExpired = true);
    try {
      try {
        await _api.cancelOrder(detail.id);
      } catch (_) {
        // The server may already have auto-cancelled the expired order.
      }
      if (!mounted) return;
      await _load();
      if (mounted) {
        showAppMessage(
          context,
          _detail?.status == 6 ? '订单超过 30 分钟未支付，已自动取消' : '订单已超时，请稍后刷新确认状态',
        );
      }
    } finally {
      if (mounted) setState(() => _cancellingExpired = false);
    }
  }

  Future<void> _changeStatus({required bool cancel}) async {
    final confirmed = await confirmAction(
      context,
      title: cancel ? '取消订单' : '确认收货',
      message: cancel ? '确定要取消这笔订单吗？取消后不可恢复。' : '请确认已收到商品，确认后订单将完成。',
      confirmText: cancel ? '确定取消' : '确认收货',
      destructive: cancel,
    );
    if (!confirmed) return;
    try {
      if (cancel) {
        await _api.cancelOrder(widget.orderId);
      } else {
        await _api.confirmReceipt(widget.orderId);
      }
      await _load();
    } catch (error) {
      if (mounted) showAppMessage(context, error.toString());
    }
  }

  Future<void> _pay(OrderDetail detail) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            PaymentScreen(orderIds: '${detail.id}', amount: detail.total),
      ),
    );
    await _load();
  }

  Future<void> _applyRefund(OrderDetail detail, OrderProduct product) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => RefundApplyScreen(
          orderId: detail.id,
          item: product,
          defaultMobile: detail.address?.mobile ?? '',
        ),
      ),
    );
    if (changed == true) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final detail = _detail;
    return Scaffold(
      appBar: AppBar(leading: const AppBackButton(), title: const Text('订单详情')),
      body: _loading && detail == null
          ? const LoadingView()
          : _error != null && detail == null
          ? EmptyState(
              icon: Icons.wifi_off_rounded,
              title: '订单加载失败',
              message: _error!,
              actionText: '重试',
              onAction: _load,
            )
          : detail == null
          ? const EmptyState(
              icon: Icons.description_outlined,
              title: '订单详情暂不可用',
              message: '请稍后重试。',
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SurfaceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        detail.statusText,
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '订单号 ${detail.id}',
                        style: const TextStyle(
                          color: AppColors.ink2,
                          fontSize: 12,
                        ),
                      ),
                      if (detail.createTime != null)
                        Text(
                          '下单时间 ${detail.createTime}',
                          style: const TextStyle(
                            color: AppColors.ink3,
                            fontSize: 11.5,
                          ),
                        ),
                      if (detail.status == 1) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF7ED),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFFFE0C2)),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.timer_outlined,
                                color: AppColors.accent,
                                size: 19,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _cancellingExpired
                                          ? '订单支付超时，正在自动取消'
                                          : '支付剩余时间',
                                      style: const TextStyle(
                                        color: AppColors.ink,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    const Text(
                                      '超过 30 分钟未支付，订单将自动取消',
                                      style: TextStyle(
                                        color: AppColors.ink2,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (detail.paymentDeadline != null) ...[
                                const SizedBox(width: 8),
                                Text(
                                  _cancellingExpired
                                      ? '--:--:--'
                                      : formatPaymentCountdown(_remaining),
                                  style: const TextStyle(
                                    color: AppColors.accent,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (detail.deliveryType != 3 && detail.address != null) ...[
                  const SizedBox(height: 12),
                  SurfaceCard(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.location_on_rounded,
                          color: AppColors.accent,
                          size: 22,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    detail.address!.consignee ?? '-',
                                    style: const TextStyle(
                                      color: AppColors.ink,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    detail.address!.mobile ?? '',
                                    style: const TextStyle(
                                      color: AppColors.ink2,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 5),
                              Text(
                                detail.address!.full,
                                style: const TextStyle(
                                  color: AppColors.ink2,
                                  fontSize: 12.5,
                                  height: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                SurfaceCard(
                  child: Column(
                    children: [
                      for (var i = 0; i < detail.products.length; i++) ...[
                        _DetailProduct(
                          item: detail.products[i],
                          canRefund: detail.canRefund,
                          onRefund: () =>
                              _applyRefund(detail, detail.products[i]),
                        ),
                        if (i < detail.products.length - 1) const Divider(),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SurfaceCard(
                  child: Column(
                    children: [
                      _InfoRow('商品总额', '¥${money(detail.goodsTotal)}'),
                      _InfoRow(
                        '运费',
                        detail.freight == 0
                            ? '免运费'
                            : '¥${money(detail.freight)}',
                      ),
                      const Divider(),
                      Row(
                        children: [
                          const Text(
                            '实付款',
                            style: TextStyle(
                              color: AppColors.ink,
                              fontSize: 13.5,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '¥${money(detail.total)}',
                            style: const TextStyle(
                              color: AppColors.accent,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SurfaceCard(
                  child: Column(
                    children: [
                      _InfoRow(
                        '配送方式',
                        detail.deliveryType == 2 ? '到店自提' : '快递配送',
                      ),
                      _InfoRow('支付方式', detail.payType == null ? '未支付' : '支付宝'),
                      if (detail.shopName?.isNotEmpty == true)
                        _InfoRow('店铺', detail.shopName!),
                    ],
                  ),
                ),
                if (detail.remarks?.isNotEmpty == true) ...[
                  const SizedBox(height: 12),
                  SurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '订单备注',
                          style: TextStyle(
                            color: AppColors.ink2,
                            fontSize: 12.5,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          detail.remarks!,
                          style: const TextStyle(
                            color: AppColors.ink,
                            fontSize: 13.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (detail.canCancel ||
                    detail.status == 1 ||
                    detail.canConfirm) ...[
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      if (detail.canCancel)
                        Expanded(
                          child: SizedBox(
                            height: 46,
                            child: OutlinedButton(
                              onPressed: () => _changeStatus(cancel: true),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.ink2,
                                side: const BorderSide(color: AppColors.line),
                                backgroundColor: Colors.white,
                              ),
                              child: const Text('取消订单'),
                            ),
                          ),
                        ),
                      if (detail.canCancel && detail.status == 1)
                        const SizedBox(width: 10),
                      if (detail.status == 1)
                        Expanded(
                          child: SizedBox(
                            height: 46,
                            child: FilledButton(
                              onPressed: () => _pay(detail),
                              child: const Text('去支付'),
                            ),
                          ),
                        ),
                      if (detail.canConfirm)
                        Expanded(
                          child: SizedBox(
                            height: 46,
                            child: FilledButton(
                              onPressed: () => _changeStatus(cancel: false),
                              child: const Text('确认收货'),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
    );
  }
}

class _DetailProduct extends StatelessWidget {
  const _DetailProduct({
    required this.item,
    required this.canRefund,
    required this.onRefund,
  });
  final OrderProduct item;
  final bool canRefund;
  final VoidCallback onRefund;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          SizedBox.square(
            dimension: 62,
            child: AppNetworkImage(
              url: item.image,
              borderRadius: BorderRadius.circular(9),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name ?? '商品',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.ink, fontSize: 13.5),
                ),
                Text(
                  '${item.spec} × ${item.count}',
                  style: const TextStyle(color: AppColors.ink3, fontSize: 11.5),
                ),
                if (canRefund && item.refundStatus == 0)
                  GestureDetector(
                    onTap: onRefund,
                    child: const Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: Text(
                        '申请售后',
                        style: TextStyle(
                          color: AppColors.accent,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Text(
            '¥${money(item.price * item.count)}',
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

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.label, this.value);
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Text(
            label,
            style: const TextStyle(color: AppColors.ink2, fontSize: 13),
          ),
          const Spacer(),
          Text(
            value,
            style: const TextStyle(color: AppColors.ink, fontSize: 13),
          ),
        ],
      ),
    );
  }
}
