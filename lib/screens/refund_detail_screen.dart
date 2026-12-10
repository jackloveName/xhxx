import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/json_utils.dart';
import '../models/models.dart';
import '../services/mall_api.dart';
import '../widgets/common.dart';

class RefundDetailScreen extends StatefulWidget {
  const RefundDetailScreen({super.key, required this.refundId});
  final int refundId;

  @override
  State<RefundDetailScreen> createState() => _RefundDetailScreenState();
}

class _RefundDetailScreenState extends State<RefundDetailScreen> {
  final _api = MallApi();
  RefundDetail? _detail;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final detail = await _api.refundDetail(widget.refundId);
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  Future<void> _cancel() async {
    final confirmed = await confirmAction(
      context,
      title: '撤销申请',
      message: '撤销后本次售后申请将关闭。',
      confirmText: '确定撤销',
      cancelText: '再想想',
      destructive: true,
    );
    if (!confirmed) return;
    try {
      await _api.cancelRefund(widget.refundId);
      await _load();
    } catch (error) {
      if (mounted) showAppMessage(context, error.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final detail = _detail;
    return Scaffold(
      appBar: AppBar(leading: const AppBackButton(), title: const Text('售后详情')),
      body: _loading && detail == null
          ? const LoadingView()
          : _error != null && detail == null
          ? EmptyState(
              icon: Icons.wifi_off_rounded,
              title: '售后详情加载失败',
              message: _error!,
              actionText: '重试',
              onAction: _load,
            )
          : detail == null
          ? const SizedBox.shrink()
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
                        '退款单号 ${detail.id} · 订单 ${detail.orderId}',
                        style: const TextStyle(
                          color: AppColors.ink2,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SurfaceCard(
                  child: Column(
                    children: detail.products
                        .map(
                          (item) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 7),
                            child: Row(
                              children: [
                                SizedBox.square(
                                  dimension: 58,
                                  child: AppNetworkImage(
                                    url: item.image,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.name ?? '商品',
                                        style: const TextStyle(
                                          color: AppColors.ink,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                      Text(
                                        '${item.spec} × ${item.count}',
                                        style: const TextStyle(
                                          color: AppColors.ink3,
                                          fontSize: 11.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
                const SizedBox(height: 12),
                SurfaceCard(
                  child: Column(
                    children: [
                      _row('退款金额', '¥${money(detail.amount)}'),
                      _row('售后类型', detail.applyType == 2 ? '退货退款' : '仅退款'),
                      _row('是否收到货', detail.received ? '已收到' : '未收到'),
                      if (detail.mobile?.isNotEmpty == true)
                        _row('联系电话', detail.mobile!),
                    ],
                  ),
                ),
                if (detail.description?.isNotEmpty == true) ...[
                  const SizedBox(height: 12),
                  SurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '退款说明',
                          style: TextStyle(
                            color: AppColors.ink2,
                            fontSize: 12.5,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          detail.description!,
                          style: const TextStyle(
                            color: AppColors.ink,
                            fontSize: 13.5,
                            height: 1.55,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (detail.canCancel) ...[
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 46,
                    child: OutlinedButton(
                      onPressed: _cancel,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.ink2,
                        side: const BorderSide(color: AppColors.line),
                        backgroundColor: Colors.white,
                      ),
                      child: const Text('撤销申请'),
                    ),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _row(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Text(
          label,
          style: const TextStyle(color: AppColors.ink2, fontSize: 13),
        ),
        const Spacer(),
        Text(value, style: const TextStyle(color: AppColors.ink, fontSize: 13)),
      ],
    ),
  );
}
