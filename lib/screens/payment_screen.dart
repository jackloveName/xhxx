import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_config.dart';
import '../core/app_theme.dart';
import '../core/json_utils.dart';
import '../services/api_client.dart';
import '../services/mall_api.dart';
import '../widgets/common.dart';

enum _PayState { idle, paying, waiting, success, failed }

class PaymentScreen extends StatefulWidget {
  const PaymentScreen({
    super.key,
    required this.orderIds,
    required this.amount,
  });

  final String orderIds;
  final double amount;

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen>
    with WidgetsBindingObserver {
  final _api = MallApi();
  _PayState _state = _PayState.idle;
  String? _message;
  Timer? _pollTimer;
  int _pollGeneration = 0;
  bool _checkingPaid = false;
  bool _awaitingAlipayReturn = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollGeneration++;
    _pollTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !_awaitingAlipayReturn) return;
    _resumePaymentConfirmation();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: AppBackButton(
          onPressed: () => Navigator.pop(context, _state == _PayState.success),
        ),
        title: Text(_state == _PayState.success ? '支付结果' : '收银台'),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.pop(context, _state == _PayState.success),
            child: const Text('关闭', style: TextStyle(color: AppColors.ink2)),
          ),
        ],
      ),
      body: _state == _PayState.success ? _success() : _payContent(),
      bottomNavigationBar: _state == _PayState.success ? null : _payBar(),
    );
  }

  Widget _success() => SafeArea(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const Spacer(),
          Container(
            width: 82,
            height: 82,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.success.withValues(alpha: 0.12),
            ),
            child: const Icon(
              Icons.check_rounded,
              color: AppColors.success,
              size: 44,
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            '支付成功',
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 24,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            '¥${money(widget.amount)}',
            style: const TextStyle(
              color: AppColors.accent,
              fontSize: 28,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '订单号 ${widget.orderIds}',
            style: const TextStyle(color: AppColors.ink3, fontSize: 12),
          ),
          const Spacer(),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('查看订单'),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _payContent() => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      SurfaceCard(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
        child: Column(
          children: [
            const Text(
              '支付金额',
              style: TextStyle(color: AppColors.ink3, fontSize: 12.5),
            ),
            const SizedBox(height: 6),
            Text.rich(
              TextSpan(
                children: [
                  const TextSpan(text: '¥', style: TextStyle(fontSize: 18)),
                  TextSpan(
                    text: money(widget.amount),
                    style: const TextStyle(fontSize: 36),
                  ),
                ],
              ),
              style: const TextStyle(
                color: AppColors.ink,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              '订单号 ${widget.orderIds}',
              style: const TextStyle(color: AppColors.ink3, fontSize: 11.5),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      SurfaceCard(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: SizedBox(
          height: 60,
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFF1677FF),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  '支',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              const Text(
                '支付宝',
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const Spacer(),
              const Icon(
                Icons.check_circle_rounded,
                color: AppColors.accent,
                size: 20,
              ),
            ],
          ),
        ),
      ),
      if (_message != null) ...[
        const SizedBox(height: 12),
        Text(
          _message!,
          style: const TextStyle(
            color: AppColors.accent,
            fontSize: 12.5,
            height: 1.5,
          ),
        ),
      ],
      const SizedBox(height: 16),
      const Text(
        '支付由支付宝完成，小花心选不保存你的支付账户信息。',
        style: TextStyle(color: AppColors.ink3, fontSize: 11.5, height: 1.5),
      ),
    ],
  );

  Widget _payBar() => SafeArea(
    top: false,
    child: Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_state == _PayState.waiting)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  SizedBox(width: 8),
                  Text(
                    '等待支付宝返回结果…',
                    style: TextStyle(color: AppColors.ink2, fontSize: 13),
                  ),
                ],
              ),
            ),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: FilledButton(
              onPressed:
                  _state == _PayState.paying || _state == _PayState.waiting
                  ? null
                  : _pay,
              child: Text('确认支付 ¥${money(widget.amount)}'),
            ),
          ),
        ],
      ),
    ),
  );

  Future<void> _pay() async {
    _pollGeneration++;
    _pollTimer?.cancel();
    _awaitingAlipayReturn = false;
    setState(() {
      _state = _PayState.paying;
      _message = null;
    });
    try {
      final ids = widget.orderIds
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      final orderInfo = await _api.payOrder(ids);
      if (orderInfo.isEmpty) {
        throw const ApiException(message: '支付参数为空，请确认后端支付宝配置');
      }
      final encoded = Uri.encodeComponent(orderInfo);
      final uris = [
        Uri.parse(
          'alipay://platformapi/startapp?appId=${AppConfig.alipayAppId}&url=$encoded',
        ),
        Uri.parse(
          'alipays://platformapi/startapp?appId=${AppConfig.alipayAppId}&url=$encoded',
        ),
      ];
      var opened = false;
      for (final uri in uris) {
        try {
          if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
            opened = true;
            break;
          }
        } catch (_) {}
      }
      if (!opened) {
        if (mounted) {
          setState(() {
            _state = _PayState.failed;
            _message = '未能拉起支付宝，请确认已安装支付宝客户端';
          });
        }
        return;
      }
      if (!mounted) return;
      _awaitingAlipayReturn = true;
      setState(() => _state = _PayState.waiting);
      _startPolling();
    } catch (error) {
      if (mounted) {
        setState(() {
          _state = _PayState.failed;
          _message = error.toString();
        });
      }
    }
  }

  void _resumePaymentConfirmation() {
    if (!mounted || _state == _PayState.success) return;
    if (_state != _PayState.waiting) {
      setState(() {
        _state = _PayState.waiting;
        _message = null;
      });
    }
    _startPolling(immediate: true);
  }

  void _startPolling({bool immediate = false}) {
    _pollTimer?.cancel();
    final generation = ++_pollGeneration;
    var attempts = 0;

    Future<void> poll() async {
      if (!mounted ||
          _state != _PayState.waiting ||
          generation != _pollGeneration) {
        return;
      }
      attempts += 1;
      final paid = await _checkPaid();
      if (!mounted || generation != _pollGeneration) return;
      if (paid) {
        _awaitingAlipayReturn = false;
        _pollTimer?.cancel();
        return;
      }
      if (attempts >= 15) {
        _pollTimer?.cancel();
        if (mounted && _state == _PayState.waiting) {
          setState(() {
            _state = _PayState.failed;
            _message = '未确认到支付结果，可稍后在订单里重新支付';
          });
        }
      }
    }

    _pollTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      poll();
    });
    if (immediate) poll();
  }

  Future<bool> _checkPaid() async {
    if (_checkingPaid) return false;
    _checkingPaid = true;
    try {
      final paid = await _api.isPaid(widget.orderIds);
      if (paid && mounted) {
        setState(() => _state = _PayState.success);
      }
      return paid;
    } catch (_) {
      return false;
    } finally {
      _checkingPaid = false;
    }
  }
}
