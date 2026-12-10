import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../core/app_version.dart';
import '../stores/session_store.dart';
import '../services/system_settings.dart';
import '../widgets/common.dart';
import 'account_cancellation_screen.dart';
import 'change_password_screen.dart';
import 'legal_document_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  void _open(BuildContext context, Widget screen) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }

  Future<void> _clearCache(BuildContext context) async {
    final confirmed = await confirmAction(
      context,
      title: '清除缓存',
      message: '将清除图片和网络请求缓存，不会删除账号、订单或收货地址。',
      confirmText: '清除',
      destructive: true,
    );
    if (!confirmed) return;
    await DefaultCacheManager().emptyCache();
    if (context.mounted) showAppMessage(context, '缓存已清理');
  }

  Future<void> _systemSettings(BuildContext context) async {
    final opened = await SystemSettings.openNotificationSettings();
    if (!opened && context.mounted) {
      showAppMessage(context, '请前往系统设置中管理通知与权限');
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionStore>();
    return Scaffold(
      appBar: AppBar(leading: const AppBackButton(), title: const Text('设置')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const GroupTitle('协议与隐私'),
          _group([
            SettingRow(
              icon: Icons.privacy_tip_outlined,
              title: '隐私政策',
              onTap: () => _open(
                context,
                const LegalDocumentScreen(document: LegalDocument.privacy),
              ),
            ),
            SettingRow(
              icon: Icons.description_outlined,
              title: '用户注册协议',
              onTap: () => _open(
                context,
                const LegalDocumentScreen(document: LegalDocument.registration),
              ),
            ),
          ]),
          const SizedBox(height: 14),
          const GroupTitle('通知与存储'),
          _group([
            SettingRow(
              icon: Icons.settings_suggest_outlined,
              title: '通知权限与系统设置',
              onTap: () => _systemSettings(context),
            ),
            SettingRow(
              icon: Icons.delete_outline_rounded,
              title: '清除缓存',
              onTap: () => _clearCache(context),
            ),
          ]),
          if (session.isLoggedIn) ...[
            const SizedBox(height: 14),
            const GroupTitle('账号与安全'),
            _group([
              SettingRow(
                icon: Icons.lock_reset_rounded,
                title: '修改密码',
                onTap: () => _open(context, const ChangePasswordScreen()),
              ),
              SettingRow(
                icon: Icons.person_off_outlined,
                title: '注销账号',
                tint: AppColors.danger,
                onTap: () => _open(context, const AccountCancellationScreen()),
              ),
            ]),
          ],
          const SizedBox(height: 14),
          const GroupTitle('关于'),
          _group([
            const SettingRow(
              icon: Icons.favorite_border_rounded,
              title: '应用名称',
              value: '小花心选',
              chevron: false,
            ),
            SettingRow(
              icon: Icons.info_outline_rounded,
              title: '当前版本',
              value: AppVersion.value,
              chevron: false,
            ),
          ]),
          const Padding(
            padding: EdgeInsets.fromLTRB(28, 22, 28, 0),
            child: Text(
              '小花心选会按隐私政策处理账号、订单和收货信息。',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.ink3,
                fontSize: 11.5,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _group(List<Widget> children) => Column(
    children: [
      for (var i = 0; i < children.length; i++) ...[
        children[i],
        if (i < children.length - 1) const SizedBox(height: 8),
      ],
    ],
  );
}
