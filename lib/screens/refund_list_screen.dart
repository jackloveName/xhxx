import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/models.dart';
import '../services/mall_api.dart';
import '../widgets/common.dart';
import 'refund_detail_screen.dart';

class RefundListScreen extends StatefulWidget {
  const RefundListScreen({super.key});
  @override
  State<RefundListScreen> createState() => _RefundListScreenState();
}

class _RefundListScreenState extends State<RefundListScreen> {
  final _api = MallApi();
  List<RefundItem> _items = const [];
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
      final items = await _api.refunds();
      if (!mounted) return;
      setState(() {
        _items = items;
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Text('退款 / 售后'),
      ),
      body: _loading && _items.isEmpty
          ? const LoadingView()
          : _error != null && _items.isEmpty
          ? EmptyState(
              icon: Icons.wifi_off_rounded,
              title: '售后记录加载失败',
              message: _error!,
              actionText: '重试',
              onAction: _load,
            )
          : _items.isEmpty
          ? const EmptyState(
              icon: Icons.assignment_return_outlined,
              title: '还没有售后记录',
              message: '在订单详情里可以对商品申请退款或退货。',
            )
          : RefreshIndicator(
              onRefresh: _load,
              color: AppColors.accent,
              child: ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: _items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final item = _items[index];
                  return GestureDetector(
                    onTap: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => RefundDetailScreen(refundId: item.id),
                        ),
                      );
                      await _load();
                    },
                    child: SurfaceCard(
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Text(
                                '退款单 ${item.id}',
                                style: const TextStyle(
                                  color: AppColors.ink2,
                                  fontSize: 12,
                                ),
                              ),
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.accent.withValues(
                                    alpha: 0.1,
                                  ),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  item.statusText,
                                  style: const TextStyle(
                                    color: AppColors.accent,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              ...item.products
                                  .take(3)
                                  .map(
                                    (product) => Padding(
                                      padding: const EdgeInsets.only(right: 8),
                                      child: SizedBox.square(
                                        dimension: 58,
                                        child: AppNetworkImage(
                                          url: product.image,
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              const Spacer(),
                              Text(
                                '共 ${item.count} 件',
                                style: const TextStyle(
                                  color: AppColors.ink3,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }
}
