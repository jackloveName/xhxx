import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'core/app_config.dart';
import 'core/app_theme.dart';
import 'core/app_version.dart';
import 'screens/cart_screen.dart';
import 'screens/home_screen.dart';
import 'screens/legal_document_screen.dart';
import 'screens/login_screen.dart';
import 'screens/profile_screen.dart';
import 'stores/app_config_store.dart';
import 'stores/borrow_store.dart';
import 'stores/cart_store.dart';
import 'stores/privacy_consent_store.dart';
import 'stores/session_store.dart';
import 'widgets/common.dart';

class XhxxApp extends StatelessWidget {
  const XhxxApp({
    super.key,
    required this.session,
    required this.cart,
    required this.privacy,
  });

  final SessionStore session;
  final CartStore cart;
  final PrivacyConsentStore privacy;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: session),
        ChangeNotifierProvider.value(value: cart),
        ChangeNotifierProvider.value(value: privacy),
        ChangeNotifierProvider(create: (_) => BorrowStore()),
        ChangeNotifierProvider(create: (_) => AppConfigStore()),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: AppConfig.brandName,
        theme: buildAppTheme(),
        locale: const Locale('zh', 'CN'),
        supportedLocales: const [Locale('zh', 'CN')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const FirstLaunchPrivacyGate(child: MainShell()),
      ),
    );
  }
}

class FirstLaunchPrivacyGate extends StatefulWidget {
  const FirstLaunchPrivacyGate({super.key, required this.child});

  final Widget child;

  @override
  State<FirstLaunchPrivacyGate> createState() => _FirstLaunchPrivacyGateState();
}

class _FirstLaunchPrivacyGateState extends State<FirstLaunchPrivacyGate> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !context.read<PrivacyConsentStore>().accepted) {
        _showConsentDialog();
      }
    });
  }

  Future<void> _showConsentDialog() async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: 0.48),
      useRootNavigator: true,
      builder: (dialogContext) => PopScope(
        canPop: false,
        child: _PrivacyConsentDialog(
          onAgree: () async {
            await context.read<PrivacyConsentStore>().accept();
            if (dialogContext.mounted) Navigator.pop(dialogContext);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _PrivacyConsentDialog extends StatelessWidget {
  const _PrivacyConsentDialog({required this.onAgree});

  final Future<void> Function() onAgree;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(26),
            boxShadow: const [
              BoxShadow(
                color: Color(0x29000000),
                blurRadius: 32,
                offset: Offset(0, 14),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: AppColors.accent.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.shield_outlined,
                            color: AppColors.accent,
                            size: 23,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '隐私保护指引',
                                style: TextStyle(
                                  color: AppColors.ink,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              SizedBox(height: 3),
                              Text(
                                '请阅读并同意后继续使用',
                                style: TextStyle(
                                  color: AppColors.ink3,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    const Text(
                      '为了向你提供商品浏览、登录、购物车、订单、支付、配送与售后服务，我们会处理必要的账号、设备和交易信息。',
                      style: TextStyle(
                        color: AppColors.ink2,
                        fontSize: 13.5,
                        height: 1.65,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: _AgreementEntry(
                            icon: Icons.description_outlined,
                            title: '用户注册协议',
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const LegalDocumentScreen(
                                  document: LegalDocument.registration,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: _AgreementEntry(
                            icon: Icons.privacy_tip_outlined,
                            title: '隐私政策',
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const LegalDocumentScreen(
                                  document: LegalDocument.privacy,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 13),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.canvas,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.lock_outline_rounded,
                            color: AppColors.success,
                            size: 15,
                          ),
                          SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              '我们仅收集实现相关服务所必需的信息。',
                              style: TextStyle(
                                color: AppColors.ink2,
                                fontSize: 11.5,
                                height: 1.45,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 46,
                            child: OutlinedButton(
                              onPressed: SystemNavigator.pop,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.ink2,
                                side: const BorderSide(color: AppColors.line),
                                padding: EdgeInsets.zero,
                              ),
                              child: const Text(
                                '不同意并退出',
                                style: TextStyle(fontSize: 13.5),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: SizedBox(
                            height: 46,
                            child: FilledButton(
                              onPressed: onAgree,
                              style: FilledButton.styleFrom(
                                padding: EdgeInsets.zero,
                              ),
                              child: const Text(
                                '同意并继续',
                                style: TextStyle(fontSize: 14.5),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AgreementEntry extends StatelessWidget {
  const _AgreementEntry({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.canvas,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          height: 52,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: [
                Icon(icon, color: AppColors.accent, size: 17),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.ink3,
                  size: 16,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  static const _skippedUpdateVersionKey = 'app.update.skipped.version';
  static const _skippedUpdateUntilKey = 'app.update.skipped.until';
  static const _optionalUpdateSkipDuration = Duration(hours: 24);

  int _index = 0;
  bool _offeredLogin = false;
  bool _showingUpdate = false;
  bool _showingLogin = false;
  String? _lastOfferedUpdateVersion;
  SessionStore? _session;
  PrivacyConsentStore? _privacy;
  bool _wasLoggedIn = false;
  bool _bootstrapQueued = false;
  bool _bootstrapped = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final session = context.read<SessionStore>();
    if (!identical(_session, session)) {
      _session?.removeListener(_onSessionChanged);
      _session = session;
      _wasLoggedIn = session.isLoggedIn;
      session.addListener(_onSessionChanged);
    }
    final privacy = context.read<PrivacyConsentStore>();
    if (!identical(_privacy, privacy)) {
      _privacy?.removeListener(_onPrivacyChanged);
      _privacy = privacy;
      privacy.addListener(_onPrivacyChanged);
      _scheduleBootstrap();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _session?.removeListener(_onSessionChanged);
    _privacy?.removeListener(_onPrivacyChanged);
    super.dispose();
  }

  void _onPrivacyChanged() {
    if (_privacy?.accepted == true) _scheduleBootstrap();
  }

  void _scheduleBootstrap() {
    if (_bootstrapped || _bootstrapQueued || _privacy?.accepted != true) return;
    _bootstrapQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || _privacy?.accepted != true) {
        _bootstrapQueued = false;
        return;
      }
      _bootstrapped = true;
      await _bootstrap();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    unawaited(_refreshOnResume());
  }

  Future<void> _refreshOnResume() async {
    if (!mounted || _privacy?.accepted != true) return;
    final session = context.read<SessionStore>();
    final config = context.read<AppConfigStore>();
    if (session.isLoggedIn) {
      await session.refreshProfile();
    }
    if (!mounted) return;
    final allowUpdateCheck = session.borrowEnabled;
    await config.refresh(allowUpdateCheck: allowUpdateCheck);
    if (!mounted) return;
    if (session.isLoggedIn) {
      context.read<CartStore>().load();
    }
    context.read<BorrowStore>().refresh(session.profile);
    if (allowUpdateCheck) {
      await _offerUpdateIfNeeded();
    }
  }

  void _onSessionChanged() {
    final session = _session;
    if (session == null) return;
    final logged = session.isLoggedIn;
    if (logged == _wasLoggedIn) return;
    _wasLoggedIn = logged;
    if (!logged && mounted) {
      if (_index != 0) setState(() => _index = 0);
      context.read<CartStore>().reset();
      context.read<BorrowStore>().reset();
      context.read<AppConfigStore>().clearUpdate();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showLogin(force: true);
      });
    } else if (logged && mounted) {
      context.read<CartStore>().load();
      context.read<BorrowStore>().refresh(session.profile);
      unawaited(_checkUpdateAfterNavigation());
    }
  }

  Future<void> _bootstrap() async {
    final config = context.read<AppConfigStore>();
    final borrow = context.read<BorrowStore>();
    final session = _session;
    await config.refresh(allowUpdateCheck: session?.borrowEnabled == true);
    if (session == null) return;
    await borrow.refresh(session.profile);
    if (!mounted) return;
    if (!session.isLoggedIn) await _showLogin();
    if (mounted && session.isLoggedIn) {
      context.read<CartStore>().load();
      borrow.refresh(session.profile);
    }
    if (session.borrowEnabled) {
      await _offerUpdateIfNeeded();
    }
  }

  Future<void> _offerUpdateIfNeeded() async {
    if (!mounted ||
        _showingUpdate ||
        _privacy?.accepted != true ||
        _session?.borrowEnabled != true) {
      if (_session?.borrowEnabled != true && mounted) {
        context.read<AppConfigStore>().clearUpdate();
      }
      return;
    }
    final update = context.read<AppConfigStore>().update;
    if (update == null) return;
    if (_lastOfferedUpdateVersion == update.version) return;
    if (!update.mandatory && await _shouldSkipUpdate(update.version)) return;
    if (!mounted || _showingUpdate) return;

    _showingUpdate = true;
    _lastOfferedUpdateVersion = update.version;
    await showDialog<void>(
      context: context,
      barrierDismissible: !update.mandatory,
      barrierColor: Colors.black.withValues(alpha: 0.52),
      useSafeArea: true,
      builder: (dialogContext) => PopScope(
        canPop: !update.mandatory,
        child: _AppUpdateDialog(
          info: update,
          onDismiss: update.mandatory
              ? null
              : () => Navigator.pop(dialogContext),
        ),
      ),
    );
    _showingUpdate = false;
    if (!update.mandatory && mounted) {
      await _skipUpdate(update.version);
    }
  }

  Future<bool> _shouldSkipUpdate(String version) async {
    final preferences = await SharedPreferences.getInstance();
    final skippedVersion = preferences.getString(_skippedUpdateVersionKey);
    final skippedUntil = preferences.getInt(_skippedUpdateUntilKey) ?? 0;
    return skippedVersion == version &&
        skippedUntil > DateTime.now().millisecondsSinceEpoch;
  }

  Future<void> _skipUpdate(String version) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_skippedUpdateVersionKey, version);
    await preferences.setInt(
      _skippedUpdateUntilKey,
      DateTime.now().add(_optionalUpdateSkipDuration).millisecondsSinceEpoch,
    );
  }

  Future<void> _showLogin({bool force = false}) async {
    final session = _session;
    if (_showingLogin ||
        session == null ||
        session.isLoggedIn ||
        (!force && _offeredLogin)) {
      return;
    }
    _offeredLogin = true;
    _showingLogin = true;
    await Navigator.of(context).push(
      PageRouteBuilder(
        fullscreenDialog: true,
        transitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (_, _, _) => const LoginScreen(showBack: false),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
    _showingLogin = false;
    if (mounted && session.isLoggedIn) {
      setState(() => _index = 0);
    }
  }

  Future<bool> _ensureLoggedIn() async {
    if (_session?.isLoggedIn == true) return true;
    final result = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => const LoginScreen()));
    return result == true && _session?.isLoggedIn == true;
  }

  Future<void> _selectTab(int index) async {
    if (index == 0) {
      setState(() => _index = 0);
      unawaited(_checkUpdateAfterNavigation());
      return;
    }
    if (!await _ensureLoggedIn()) return;
    if (!mounted) return;
    setState(() => _index = index);
    if (index == 1) context.read<CartStore>().load();
    unawaited(_checkUpdateAfterNavigation());
  }

  Future<void> _checkUpdateAfterNavigation() async {
    if (!mounted || _privacy?.accepted != true) return;
    final allowUpdateCheck = _session?.borrowEnabled == true;
    await context.read<AppConfigStore>().checkUpdate(
      allowUpdateCheck: allowUpdateCheck,
    );
    if (mounted && allowUpdateCheck) await _offerUpdateIfNeeded();
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionStore>();
    final cart = context.watch<CartStore>();
    if (!session.isLoggedIn && _index != 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _index = 0);
      });
    }
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        systemNavigationBarColor: Colors.white,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        body: IndexedStack(
          index: _index,
          children: [
            const HomeScreen(),
            CartScreen(goHome: () => setState(() => _index = 0)),
            const ProfileScreen(),
          ],
        ),
        bottomNavigationBar: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: AppColors.line)),
          ),
          child: SafeArea(
            top: false,
            child: NavigationBar(
              height: 62,
              selectedIndex: _index,
              onDestinationSelected: _selectTab,
              backgroundColor: Colors.white,
              indicatorColor: AppColors.accent.withValues(alpha: 0.1),
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              destinations: [
                const NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(
                    Icons.home_rounded,
                    color: AppColors.accent,
                  ),
                  label: '首页',
                ),
                NavigationDestination(
                  icon: _CartIcon(
                    icon: Icons.shopping_cart_outlined,
                    count: cart.totalQuantity,
                  ),
                  selectedIcon: _CartIcon(
                    icon: Icons.shopping_cart_rounded,
                    count: cart.totalQuantity,
                    selected: true,
                  ),
                  label: '购物车',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.person_outline_rounded),
                  selectedIcon: Icon(
                    Icons.person_rounded,
                    color: AppColors.accent,
                  ),
                  label: '我的',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AppUpdateDialog extends StatefulWidget {
  const _AppUpdateDialog({required this.info, required this.onDismiss});

  final AppUpdateInfo info;
  final VoidCallback? onDismiss;

  @override
  State<_AppUpdateDialog> createState() => _AppUpdateDialogState();
}

class _AppUpdateDialogState extends State<_AppUpdateDialog> {
  String? _openError;

  Future<void> _openUpdate() async {
    setState(() => _openError = null);
    try {
      final opened = await launchUrl(
        widget.info.url,
        mode: LaunchMode.externalApplication,
      );
      if (!opened && mounted) {
        setState(() => _openError = '无法打开更新地址，请稍后重试。');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _openError = '无法打开更新地址，请稍后重试。');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final update = widget.info;
    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 430,
          maxHeight: MediaQuery.sizeOf(context).height * 0.86,
        ),
        child: Material(
          color: Colors.white,
          elevation: 18,
          shadowColor: Colors.black.withValues(alpha: 0.22),
          borderRadius: BorderRadius.circular(24),
          clipBehavior: Clip.antiAlias,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0x24C2410C), Colors.white],
                        ),
                      ),
                      child: Column(
                        children: [
                          const BrandMark(size: 72),
                          const SizedBox(height: 10),
                          const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.auto_awesome_rounded,
                                size: 16,
                                color: AppColors.accent,
                              ),
                              SizedBox(width: 5),
                              Text(
                                '版本更新',
                                style: TextStyle(
                                  color: AppColors.accent,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            '应用有新版本了',
                            style: TextStyle(
                              color: AppColors.ink,
                              fontSize: 24,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '当前 ${AppVersion.value} · 最新 ${update.version}',
                            style: const TextStyle(
                              color: AppColors.ink2,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (widget.onDismiss != null)
                      Positioned(
                        top: 14,
                        right: 14,
                        child: Material(
                          color: Colors.white.withValues(alpha: 0.78),
                          shape: const CircleBorder(),
                          child: IconButton(
                            tooltip: '稍后更新',
                            onPressed: widget.onDismiss,
                            icon: const Icon(
                              Icons.close_rounded,
                              color: AppColors.ink2,
                              size: 18,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '版本 ${update.version}',
                                  style: const TextStyle(
                                    color: AppColors.ink,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  update.mandatory ? '需要更新后继续使用' : '更新后体验更稳定',
                                  style: const TextStyle(
                                    color: AppColors.ink2,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            height: 24,
                            padding: const EdgeInsets.symmetric(horizontal: 9),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: update.mandatory
                                  ? AppColors.accent
                                  : AppColors.accent.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              update.mandatory ? '必须更新' : '新版本',
                              style: TextStyle(
                                color: update.mandatory
                                    ? Colors.white
                                    : AppColors.accent,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.canvas,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(
                                  Icons.description_outlined,
                                  color: AppColors.ink,
                                  size: 17,
                                ),
                                SizedBox(width: 6),
                                Text(
                                  '本次更新',
                                  style: TextStyle(
                                    color: AppColors.ink,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxHeight: 124),
                              child: SingleChildScrollView(
                                child: Text(
                                  update.description,
                                  style: const TextStyle(
                                    color: AppColors.ink2,
                                    fontSize: 13.5,
                                    height: 1.55,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_openError != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          _openError!,
                          style: const TextStyle(
                            color: AppColors.accent,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          if (widget.onDismiss != null) ...[
                            Expanded(
                              child: SizedBox(
                                height: 46,
                                child: Material(
                                  color: const Color(0xFFF2F2F2),
                                  borderRadius: BorderRadius.circular(23),
                                  child: InkWell(
                                    onTap: widget.onDismiss,
                                    borderRadius: BorderRadius.circular(23),
                                    child: const Center(
                                      child: Text(
                                        '稍后更新',
                                        style: TextStyle(
                                          color: AppColors.ink2,
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                          ],
                          Expanded(
                            child: SizedBox(
                              height: 46,
                              child: FilledButton.icon(
                                onPressed: _openUpdate,
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(0, 46),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.open_in_new_rounded,
                                  size: 17,
                                ),
                                label: const Text('立即更新'),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.verified_user_outlined,
                            size: 14,
                            color: AppColors.ink3,
                          ),
                          SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              '更新由官方版本配置提供，账号和订单数据不会丢失',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppColors.ink3,
                                fontSize: 11.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CartIcon extends StatelessWidget {
  const _CartIcon({
    required this.icon,
    required this.count,
    this.selected = false,
  });
  final IconData icon;
  final int count;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Badge(
      isLabelVisible: count > 0,
      label: Text(count > 99 ? '99+' : '$count'),
      backgroundColor: AppColors.accent,
      child: Icon(icon, color: selected ? AppColors.accent : null),
    );
  }
}
