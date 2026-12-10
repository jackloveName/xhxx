import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../core/app_version.dart';
import '../stores/app_config_store.dart';
import '../stores/session_store.dart';
import '../widgets/common.dart';
import 'address_list_screen.dart';
import 'favorites_screen.dart';
import 'login_screen.dart';
import 'notifications_screen.dart';
import 'orders_screen.dart';
import 'profile_edit_screen.dart';
import 'refund_list_screen.dart';
import 'settings_screen.dart';
import 'webview_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key /*, required this.goHome*/});
  // final VoidCallback goHome;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<SessionStore>().refreshProfile();
    });
  }

  Future<void> _login() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const LoginScreen()));
  }

  Future<void> _logout() async {
    final confirmed = await confirmAction(
      context,
      title: '确认退出登录？',
      message: '退出后需要重新登录才能查看订单、收藏和收货地址。',
      confirmText: '退出登录',
      destructive: true,
    );
    if (!mounted) return;
    if (confirmed) await context.read<SessionStore>().signOut();
  }

  Future<void> _open(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionStore>();
    final config = context.watch<AppConfigStore>();
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 30),
          children: [
            _header(session),
            const SizedBox(height: 12),
            _group([
              _row(
                Icons.inventory_2_outlined,
                '我的订单',
                () => _open(const OrdersScreen()),
              ),
              _row(
                Icons.assignment_return_outlined,
                '退款 / 售后',
                () => _open(const RefundListScreen()),
              ),
              _row(
                Icons.favorite_border_rounded,
                '我的收藏',
                () => _open(const FavoritesScreen()),
              ),
              _row(
                Icons.notifications_none_rounded,
                '消息通知',
                () => _open(const NotificationsScreen()),
              ),
            ]),
            const SizedBox(height: 12),
            _group([
              if (config.serviceUrl != null)
                _row(
                  Icons.chat_bubble_outline_rounded,
                  '专属客服',
                  () => _open(
                    WebViewScreen(title: '专属客服', url: config.serviceUrl!),
                  ),
                ),
              _row(
                Icons.location_on_outlined,
                '收货地址',
                () => _open(const AddressListScreen()),
              ),
              _row(
                Icons.settings_outlined,
                '设置',
                () => _open(const SettingsScreen()),
              ),
            ]),
            if (session.isLoggedIn) ...[
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SizedBox(
                  height: 46,
                  child: OutlinedButton(
                    onPressed: _logout,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.ink2,
                      side: const BorderSide(color: Colors.transparent),
                      backgroundColor: const Color(0xFFF1F1F1),
                    ),
                    child: const Text('退出登录'),
                  ),
                ),
              ),
            ],
            Padding(
              padding: EdgeInsets.fromLTRB(28, 20, 28, 0),
              child: Text(
                '小花心选 v${AppVersion.value}\n本应用由小花心选直营，商品与售后由平台统一提供。',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.ink3,
                  fontSize: 11.5,
                  height: 1.7,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(SessionStore session) {
    final logged = session.isLoggedIn;
    final profile = session.profile;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: GestureDetector(
        onTap: logged
            ? () async {
                await _open(const ProfileEditScreen());
                if (mounted) await session.refreshProfile(fresh: true);
              }
            : _login,
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0x30C2410C), Color(0xFFFDF6F0)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.accent.withValues(alpha: 0.12)),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      SizedBox(
                        width: 66,
                        height: 66,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            ClipOval(
                              child: profile?.avatarPath != null
                                  ? AppNetworkImage(
                                      url: profile!.avatarPath,
                                      fit: BoxFit.cover,
                                      width: 66,
                                      height: 66,
                                    )
                                  : const ColoredBox(color: Colors.white),
                            ),
                            if (profile?.avatarPath == null)
                              Center(
                                child: Text(
                                  logged && profile != null
                                      ? profile.displayName.substring(0, 1)
                                      : '心',
                                  style: const TextStyle(
                                    color: AppColors.accent,
                                    fontSize: 24,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            DecoratedBox(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.accent.withValues(
                                    alpha: 0.5,
                                  ),
                                  width: 2,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (logged)
                        Positioned(
                          right: -2,
                          bottom: -2,
                          child: Container(
                            width: 18,
                            height: 18,
                            decoration: const BoxDecoration(
                              color: AppColors.success,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.check_rounded,
                              color: Colors.white,
                              size: 12,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                logged && profile != null
                                    ? profile.displayName
                                    : '点击登录 / 注册',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.ink,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (logged) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.success.withValues(
                                    alpha: 0.1,
                                  ),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: const Text(
                                  '已登录',
                                  style: TextStyle(
                                    color: AppColors.success,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          logged
                              ? maskMobile(profile?.mobile)
                              : '登录后可查看购物车、订单和收货地址',
                          style: const TextStyle(
                            color: AppColors.ink2,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.ink3,
                  ),
                ],
              ),
              if (logged) ...[
                const SizedBox(height: 16),
                Container(
                  height: 34,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.verified_user_outlined,
                        color: AppColors.success,
                        size: 15,
                      ),
                      SizedBox(width: 7),
                      Text(
                        '账号已登录，购物车、订单和收货地址已同步',
                        style: TextStyle(color: AppColors.ink2, fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _group(List<Widget> rows) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Column(
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          rows[i],
          if (i < rows.length - 1) const SizedBox(height: 8),
        ],
      ],
    ),
  );

  Widget _row(IconData icon, String title, VoidCallback onTap) =>
      SettingRow(icon: icon, title: title, onTap: onTap);
}
