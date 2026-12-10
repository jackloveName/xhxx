import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_theme.dart';
import '../core/json_utils.dart';
import '../models/models.dart';
import '../services/mall_api.dart';
import '../widgets/common.dart';

class RefundApplyScreen extends StatefulWidget {
  const RefundApplyScreen({
    super.key,
    required this.orderId,
    required this.item,
    required this.defaultMobile,
  });

  final int orderId;
  final OrderProduct item;
  final String defaultMobile;

  @override
  State<RefundApplyScreen> createState() => _RefundApplyScreenState();
}

class _RefundApplyScreenState extends State<RefundApplyScreen> {
  final _api = MallApi();
  final _description = TextEditingController();
  late final TextEditingController _amount;
  late final TextEditingController _mobile;
  int _applyType = 1;
  int _reason = 1;
  bool _received = false;
  bool _submitting = false;

  static const _reasons = <(int, String)>[
    (1, '不想要了'),
    (2, '商品质量问题'),
    (3, '商品与描述不符'),
    (4, '包装破损'),
    (5, '发错货'),
    (6, '其他'),
  ];

  @override
  void initState() {
    super.initState();
    _amount = TextEditingController(
      text: money(
        widget.item.price * (widget.item.count < 1 ? 1 : widget.item.count),
      ),
    );
    _mobile = TextEditingController(text: widget.defaultMobile);
  }

  @override
  void dispose() {
    _description.dispose();
    _amount.dispose();
    _mobile.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final amount = double.tryParse(_amount.text);
    if (amount == null || amount <= 0) {
      showAppMessage(context, '请输入退款金额');
      return;
    }
    if (_description.text.trim().isEmpty) {
      showAppMessage(context, '请填写退款说明');
      return;
    }
    if (!RegExp(r'^1\d{10}$').hasMatch(_mobile.text.trim())) {
      showAppMessage(context, '手机号格式不正确');
      return;
    }
    setState(() => _submitting = true);
    try {
      await _api.applyRefund(
        orderId: widget.orderId,
        orderItemId: widget.item.id,
        amount: amount,
        count: widget.item.count < 1 ? 1 : widget.item.count,
        reason: _reason,
        description: _description.text.trim(),
        mobile: _mobile.text.trim(),
        received: _received,
        applyType: _applyType,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) showAppMessage(context, error.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: AppBackButton(onPressed: () => Navigator.pop(context, false)),
        title: const Text('申请售后'),
        actions: [
          TextButton(
            onPressed: _submitting ? null : _submit,
            child: _submitting
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('提交', style: TextStyle(color: AppColors.accent)),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SurfaceCard(
            child: Row(
              children: [
                SizedBox.square(
                  dimension: 62,
                  child: AppNetworkImage(
                    url: widget.item.image,
                    borderRadius: BorderRadius.circular(9),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.item.name ?? '商品',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 13.5,
                        ),
                      ),
                      Text(
                        '${widget.item.spec} × ${widget.item.count}',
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
          const SizedBox(height: 12),
          SurfaceCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _row(
                  '售后类型',
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _choice('仅退款', 1),
                      const SizedBox(width: 7),
                      _choice('退货退款', 2),
                    ],
                  ),
                ),
                const Divider(indent: 14),
                SwitchListTile.adaptive(
                  value: _received,
                  onChanged: (value) => setState(() => _received = value),
                  activeTrackColor: AppColors.accent,
                  title: const Text(
                    '是否已收到货',
                    style: TextStyle(color: AppColors.ink, fontSize: 14),
                  ),
                ),
                const Divider(indent: 14),
                _row(
                  '退款金额',
                  SizedBox(
                    width: 150,
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _amount,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'^\d*\.?\d{0,2}'),
                              ),
                            ],
                            textAlign: TextAlign.right,
                            style: const TextStyle(
                              color: AppColors.ink,
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        const Text(
                          ' 元',
                          style: TextStyle(color: AppColors.ink3, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                ),
                const Divider(indent: 14),
                _row(
                  '退款原因',
                  DropdownButtonHideUnderline(
                    child: DropdownButton<int>(
                      value: _reason,
                      isDense: true,
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 14,
                      ),
                      items: _reasons
                          .map(
                            (item) => DropdownMenuItem(
                              value: item.$1,
                              child: Text(item.$2),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) setState(() => _reason = value);
                      },
                    ),
                  ),
                ),
                const Divider(indent: 14),
                _row(
                  '联系电话',
                  SizedBox(
                    width: 160,
                    child: TextField(
                      controller: _mobile,
                      keyboardType: TextInputType.phone,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(11),
                      ],
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '退款说明',
                  style: TextStyle(color: AppColors.ink2, fontSize: 12.5),
                ),
                const SizedBox(height: 7),
                TextField(
                  controller: _description,
                  minLines: 3,
                  maxLines: 5,
                  decoration: const InputDecoration(hintText: '请描述遇到的问题'),
                  style: const TextStyle(color: AppColors.ink, fontSize: 14),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _choice(String text, int type) => GestureDetector(
    onTap: () => setState(() => _applyType = type),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
      decoration: BoxDecoration(
        color: _applyType == type
            ? AppColors.accent.withValues(alpha: 0.1)
            : const Color(0xFFF4F4F4),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: _applyType == type ? AppColors.accent : AppColors.ink2,
          fontSize: 13,
        ),
      ),
    ),
  );

  Widget _row(String label, Widget trailing) => SizedBox(
    height: 54,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          Text(
            label,
            style: const TextStyle(color: AppColors.ink2, fontSize: 14),
          ),
          const Spacer(),
          trailing,
        ],
      ),
    ),
  );
}
