import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../services/api_client.dart';
import '../services/mall_api.dart';
import '../stores/session_store.dart';
import '../widgets/common.dart';

class AccountCancellationScreen extends StatefulWidget {
  const AccountCancellationScreen({super.key});
  @override
  State<AccountCancellationScreen> createState() =>
      _AccountCancellationScreenState();
}

class _AccountCancellationScreenState extends State<AccountCancellationScreen> {
  final _api = MallApi();
  bool _submitting = false;

  Future<void> _destroy({bool force = false}) async {
    final confirmed = await confirmAction(
      context,
      title: force ? '强制注销账号？' : '确认注销账号？',
      message: force ? '账号下可能还有未处理事项，强制注销后仍将退出并停止使用。' : '注销后账号将无法继续使用，此操作不可撤销。',
      confirmText: force ? '强制注销' : '确认注销',
      destructive: true,
    );
    if (!confirmed) return;
    setState(() => _submitting = true);
    try {
      await _api.destroyUser(force: force);
      if (!mounted) return;
      await context.read<SessionStore>().signOut();
      if (mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } catch (error) {
      if (!mounted) return;
      if (error is ApiException &&
          error.code == 'A00001' &&
          !force &&
          mounted) {
        await _destroy(force: true);
      } else {
        showAppMessage(context, error.toString());
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(leading: const AppBackButton(), title: const Text('注销账号')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SurfaceCard(
            padding: const EdgeInsets.all(18),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '注销须确认',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 10),
                Text(
                  '注销后，当前账号将退出登录并停止使用。请确认账号下没有待处理订单、售后或需要保留的账号资料。',
                  style: TextStyle(
                    color: AppColors.ink2,
                    fontSize: 13.5,
                    height: 1.65,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 50,
            child: FilledButton(
              onPressed: _submitting ? null : _destroy,
              style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
              child: Text(_submitting ? '正在处理' : '注销账号'),
            ),
          ),
        ],
      ),
    );
  }
}
