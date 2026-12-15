import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/json_utils.dart';
import '../core/payment_countdown.dart';
import '../models/models.dart';
import '../services/mall_api.dart';
import '../widgets/common.dart';
import 'order_detail_screen.dart';
import 'payment_screen.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({
    super.key,
    this.startsUnpaid = false,
    this.expectedOrderIds = const {},
  });
  final bool startsUnpaid;
  final Set<int> expectedOrderIds;

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  final _api = MallApi();
  late int? _status;
  List<OrderItem> _orders = const [];
  bool _loading = true;
  String? _error;
  int _loadGeneration = 0;
  Timer? _countdownTimer;
  DateTime _now = DateTime.now();
  final Set<int> _autoCancelHandledIds = {};
  bool _cancellingExpired = false;

  static const _filters = <(int?, String)>[
    (null, '全部'),
    (1, '待付款'),
    (2, '待发货'),
    (3, '待收货'),
    (5, '已完成'),
  ];

  @override
  void initState() {
    super.initState();
    _status = widget.startsUnpaid ? 1 : null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final generation = ++_loadGeneration;
    final requestedStatus = _status;
    _countdownTimer?.cancel();
    _countdownTimer = null;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      const retryDelays = <Duration>[
        Duration.zero,
        Duration(milliseconds: 350),
        Duration(milliseconds: 800),
        Duration(milliseconds: 1400),
      ];
      List<OrderItem> list = const [];
      for (var attempt = 0; attempt < retryDelays.length; attempt++) {
        final delay = retryDelays[attempt];
        if (delay > Duration.zero) await Future<void>.delayed(delay);
        if (!mounted ||
            generation != _loadGeneration ||
            requestedStatus != _status) {
          return;
        }
        list = await _api.orders(status: requestedStatus);
        if (!mounted ||
            generation != _loadGeneration ||
            requestedStatus != _status) {
          return;
        }
        final expectedIds = widget.expectedOrderIds;
        if (expectedIds.isEmpty ||
            list.any((order) => expectedIds.contains(order.id))) {
          break;
        }
      }
      setState(() {
        _orders = list;
        _loading = false;
      });
      _refreshCountdownTimer();
    } catch (error) {
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  void _refreshCountdownTimer() {
    _countdownTimer?.cancel();
    _countdownTimer = null;
    _now = DateTime.now();
    final unpaid = _orders
        .where((order) => order.status == 1 && order.paymentDeadline != null)
        .toList();
    if (unpaid.isEmpty) return;

    _cancelExpiredOrders(unpaid);
    final hasFutureDeadline = unpaid.any(
      (order) =>
          paymentRemaining(order.paymentDeadline!, now: _now) > Duration.zero,
    );
    if (!hasFutureDeadline) return;

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _now = DateTime.now());
      _cancelExpiredOrders(_orders);
    });
  }

  void _cancelExpiredOrders(List<OrderItem> orders) {
    if (_cancellingExpired) return;
    final expired = orders.where((order) {
      if (order.status != 1) return false;
      final deadline = order.paymentDeadline;
      if (deadline == null || deadline.isAfter(_now)) return false;
      return !_autoCancelHandledIds.contains(order.id);
    }).toList();
    if (expired.isEmpty) return;

    _cancellingExpired = true;
    for (final order in expired) {
      _autoCancelHandledIds.add(order.id);
    }
    _runExpiredCancellations(expired);
  }

  Future<void> _runExpiredCancellations(List<OrderItem> expired) async {
    try {
      for (final order in expired) {
        try {
          await _api.cancelOrder(order.id);
        } catch (_) {
          // The server may already have auto-cancelled the expired order.
        }
      }
      if (mounted) await _load();
    } finally {
      _cancellingExpired = false;
    }
  }

  Future<void> _pay(OrderItem order) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            PaymentScreen(orderIds: '${order.id}', amount: order.amount),
      ),
    );
    await _load();
  }

  Future<void> _openDetail(OrderItem order) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => OrderDetailScreen(orderId: order.id)),
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(leading: const AppBackButton(), title: const Text('我的订单')),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Row(
              children: _filters
                  .map(
                    (filter) => Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: GestureDetector(
                          onTap: () {
                            setState(() => _status = filter.$1);
                            _load();
                          },
                          child: Container(
                            height: 40,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: _status == filter.$1
                                  ? AppColors.ink
                                  : const Color(0xFFF3F3F3),
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: Text(
                              filter.$2,
                              style: TextStyle(
                                color: _status == filter.$1
                                    ? Colors.white
                                    : AppColors.ink2,
                                fontSize: 12.5,
                                fontWeight: _status == filter.$1
                                    ? FontWeight.w500
                                    : FontWeight.w400,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          const Divider(height: 1),
          Expanded(child: _content()),
        ],
      ),
    );
  }

  Widget _content() {
    if (_loading && _orders.isEmpty) return const LoadingView();
    if (_error != null && _orders.isEmpty) {
      return EmptyState(
        icon: Icons.wifi_off_rounded,
        title: '订单加载失败',
        message: _error!,
        actionText: '重试',
        onAction: _load,
      );
    }
    if (_orders.isEmpty) {
      return const EmptyState(
        icon: Icons.inventory_2_outlined,
        title: '这里还没有订单',
        message: '下单后可以在这里查看订单状态。',
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      color: AppColors.accent,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _orders.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) => _OrderCard(
          order: _orders[index],
          now: _now,
          onPay: () => _pay(_orders[index]),
          onDetail: () => _openDetail(_orders[index]),
        ),
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({
    required this.order,
    required this.now,
    required this.onPay,
    required this.onDetail,
  });

  final OrderItem order;
  final DateTime now;
  final VoidCallback onPay;
  final VoidCallback onDetail;

  @override
  Widget build(BuildContext context) {
    final deadline = order.paymentDeadline;
    final remaining = deadline == null
        ? null
        : paymentRemaining(deadline, now: now);
    final expired = remaining == Duration.zero;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '订单号 ${order.id}',
                style: const TextStyle(color: AppColors.ink2, fontSize: 12),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: (order.status == 1 ? AppColors.accent : AppColors.ink2)
                      .withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  order.statusText,
                  style: TextStyle(
                    color: order.status == 1
                        ? AppColors.accent
                        : AppColors.ink2,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          if (order.status == 1 && remaining != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF7ED),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.timer_outlined,
                    color: AppColors.accent,
                    size: 16,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      expired ? '订单已超时，正在自动取消' : '支付剩余时间',
                      style: const TextStyle(
                        color: AppColors.ink2,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  Text(
                    expired ? '--:--:--' : formatPaymentCountdown(remaining),
                    style: const TextStyle(
                      color: AppColors.accent,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              ...order.products
                  .take(3)
                  .map(
                    (product) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: SizedBox.square(
                        dimension: 62,
                        child: AppNetworkImage(
                          url: product.image,
                          borderRadius: BorderRadius.circular(9),
                        ),
                      ),
                    ),
                  ),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '¥${money(order.amount)}',
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    '共 ${order.itemCount} 件',
                    style: const TextStyle(color: AppColors.ink3, fontSize: 11),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              SizedBox(
                height: 40,
                child: OutlinedButton(
                  onPressed: onDetail,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.ink2,
                    side: const BorderSide(color: AppColors.line),
                  ),
                  child: const Text('订单详情'),
                ),
              ),
              if (order.status == 1) ...[
                const SizedBox(width: 10),
                SizedBox(
                  height: 40,
                  child: FilledButton(
                    onPressed: onPay,
                    child: const Text('去支付'),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
