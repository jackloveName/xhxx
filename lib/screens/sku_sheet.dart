import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/json_utils.dart';
import '../models/models.dart';
import '../widgets/common.dart';

class SkuSelection {
  const SkuSelection({required this.skuId, required this.count});
  final int skuId;
  final int count;
}

class SkuSheet extends StatefulWidget {
  const SkuSheet({super.key, required this.detail, required this.buyNow});

  final ProductDetail detail;
  final bool buyNow;

  @override
  State<SkuSheet> createState() => _SkuSheetState();
}

class _SkuSheetState extends State<SkuSheet> {
  int? _skuId;
  int _quantity = 1;

  Sku? get _selectedSku {
    final skus = widget.detail.skus;
    if (_skuId != null) {
      return skus.where((sku) => sku.id == _skuId).firstOrNull ??
          (skus.isEmpty ? null : skus.first);
    }
    return skus.where((sku) => _available(sku) > 0).firstOrNull ??
        (skus.isEmpty ? null : skus.first);
  }

  int _available(Sku sku) => sku.availableStock(
    supplierDeliveryType: widget.detail.supplierDeliveryType,
  );

  bool _isAvailable(Sku sku) =>
      sku.available(supplierDeliveryType: widget.detail.supplierDeliveryType);

  @override
  Widget build(BuildContext context) {
    final selected = _selectedSku;
    final price = selected?.price ?? widget.detail.price ?? 0;
    return SafeArea(
      top: false,
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFD8D8DC),
                borderRadius: BorderRadius.circular(9),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 12, 18),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox.square(
                    dimension: 82,
                    child: AppNetworkImage(
                      url: selected?.image ?? widget.detail.gallery.firstOrNull,
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '¥${money(price)}',
                          style: const TextStyle(
                            color: AppColors.accent,
                            fontSize: 23,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          selected?.name ?? widget.detail.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.ink2,
                            fontSize: 13,
                          ),
                        ),
                        if (selected != null &&
                            selected.specPairs.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            selected.specPairs
                                .map((e) => '${e.$1}：${e.$2}')
                                .join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.ink3,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xFFF3F3F3),
                    ),
                    icon: const Icon(Icons.close_rounded, size: 19),
                  ),
                ],
              ),
            ),
            const Divider(),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (widget.detail.skus.isNotEmpty) ...[
                      const Text(
                        '选择规格',
                        style: TextStyle(
                          color: AppColors.ink2,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 9,
                        runSpacing: 9,
                        children: widget.detail.skus.map((sku) {
                          final active = sku.id == selected?.id;
                          final available = _isAvailable(sku);
                          return GestureDetector(
                            onTap: available
                                ? () => setState(() {
                                    _skuId = sku.id;
                                    final stock = _available(sku)
                                        .clamp(1, 999999);
                                    _quantity = _quantity.clamp(1, stock);
                                  })
                                : null,
                            child: Container(
                              constraints: const BoxConstraints(minWidth: 108),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 13,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: active
                                    ? AppColors.accent.withValues(alpha: 0.08)
                                    : const Color(0xFFF8F8F8),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: active
                                      ? AppColors.accent
                                      : Colors.transparent,
                                  width: 1.3,
                                ),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    sku.specText,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: active
                                          ? AppColors.accent
                                          : available
                                          ? AppColors.ink2
                                          : AppColors.ink3,
                                      fontSize: 13,
                                      fontWeight: active
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                    ),
                                  ),
                                  if (sku.price != null) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      '¥${money(sku.price!)}',
                                      style: TextStyle(
                                        color: AppColors.ink2.withValues(
                                          alpha: 0.7,
                                        ),
                                        fontSize: 10.5,
                                      ),
                                    ),
                                  ],
                                  if (!available)
                                    const Text(
                                      '缺货',
                                      style: TextStyle(
                                        color: AppColors.ink3,
                                        fontSize: 9.5,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 22),
                    ],
                    Row(
                      children: [
                        const Text(
                          '数量',
                          style: TextStyle(
                            color: AppColors.ink2,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          selected == null
                              ? '请选择规格'
                              : _isAvailable(selected)
                              ? '库存 ${_available(selected)} 件'
                              : '该规格暂时缺货',
                          style: const TextStyle(
                            color: AppColors.ink3,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        _StepButton(
                          icon: Icons.remove_rounded,
                          onTap: () => setState(() {
                            _quantity = (_quantity - 1).clamp(1, 999999);
                          }),
                        ),
                        SizedBox(
                          width: 44,
                          child: Text(
                            '$_quantity',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppColors.ink,
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        _StepButton(
                          icon: Icons.add_rounded,
                          onTap: selected == null
                              ? null
                              : () => setState(() {
                                  final max = _available(selected)
                                      .clamp(1, 999999);
                                  _quantity = (_quantity + 1).clamp(1, max);
                                }),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  onPressed: selected == null || !_isAvailable(selected)
                      ? null
                      : () => Navigator.pop(
                          context,
                          SkuSelection(skuId: selected.id, count: _quantity),
                        ),
                  child: Text(widget.buyNow ? '立即购买' : '加入购物车'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, this.onTap});
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFF4F4F4),
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: 44,
          height: 44,
          child: Icon(
            icon,
            size: 18,
            color: onTap == null ? AppColors.ink3 : AppColors.ink,
          ),
        ),
      ),
    );
  }
}

extension<T> on List<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
