import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/app_config.dart';
import '../core/app_theme.dart';
import '../services/api_client.dart';
import '../services/mall_api.dart';
import '../stores/borrow_store.dart';
import '../stores/cart_store.dart';
import '../stores/session_store.dart';
import '../widgets/common.dart';
import 'legal_document_screen.dart';

enum _LoginMode { code, password }

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.showBack = true});
  final bool showBack;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _api = MallApi();
  final _mobile = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  _LoginMode _mode = _LoginMode.code;
  bool _agreed = false;
  bool _showPassword = false;
  bool _loading = false;
  bool _sending = false;
  int _countdown = 0;
  Timer? _timer;
  String? _error;
  String? _hint;

  @override
  void dispose() {
    _timer?.cancel();
    _mobile.dispose();
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  bool _validMobile(String value) =>
      RegExp(r'^1\d{10}$').hasMatch(value.trim());

  Future<void> _sendCode() async {
    if (!_agreed) {
      setState(() => _error = '请先阅读并勾选用户注册协议和隐私政策');
      return;
    }
    if (!_validMobile(_mobile.text)) {
      setState(() => _error = '请输入正确的手机号');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
      _hint = null;
    });
    try {
      await _api.sendLoginCode(_mobile.text.trim());
      if (!mounted) return;
      setState(() {
        _hint = '验证码已发送';
        _countdown = 60;
      });
      _timer?.cancel();
      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted || _countdown <= 1) {
          timer.cancel();
          if (mounted) setState(() => _countdown = 0);
          return;
        }
        setState(() => _countdown -= 1);
      });
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _submit() async {
    if (!_agreed) {
      setState(() => _error = '请先阅读并勾选用户注册协议和隐私政策');
      return;
    }
    final mobile = _mobile.text.trim();
    if (!_validMobile(mobile)) {
      setState(() => _error = '请输入正确的手机号');
      return;
    }
    if (_mode == _LoginMode.code && _code.text.length != 6) {
      setState(() => _error = '请输入 6 位验证码');
      return;
    }
    if (_mode == _LoginMode.password && _password.text.isEmpty) {
      setState(() => _error = '请输入密码');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final session = context.read<SessionStore>();
    final cart = context.read<CartStore>();
    final borrow = context.read<BorrowStore>();
    try {
      final result = _mode == _LoginMode.code
          ? await _api.loginWithCode(mobile, _code.text)
          : await _api.login(mobile, _password.text);
      final token = result.token;
      if (token == null || token.isEmpty) {
        throw const ApiException(message: '登录失败：未返回 token');
      }
      await session.signIn(token, null);
      await session.refreshProfile(fresh: true);
      await Future.wait([cart.load(), borrow.refresh(session.profile)]);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: widget.showBack
            ? AppBackButton(onPressed: () => Navigator.pop(context))
            : null,
        title: const Text('登录'),
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 30),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  BrandMark(),
                  SizedBox(width: 9),
                  Text(
                    AppConfig.brandName,
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 1.4,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 38),
              const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '欢迎回来',
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 34,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.only(top: 9, left: 5),
                    child: CircleAvatar(
                      radius: 3.5,
                      backgroundColor: AppColors.brand,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Text(
                '把值得的好物带进日常，也把生活过成自己喜欢的样子。',
                style: TextStyle(
                  color: AppColors.ink2,
                  fontSize: 13,
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 28),
              Row(
                children: [
                  _modeButton('验证码登录', _LoginMode.code),
                  const SizedBox(width: 28),
                  _modeButton('密码登录', _LoginMode.password),
                ],
              ),
              const SizedBox(height: 20),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: appShadow,
                ),
                child: Column(
                  children: [
                    _inputField(
                      icon: Icons.phone_iphone_rounded,
                      hint: '请输入手机号',
                      controller: _mobile,
                      keyboardType: TextInputType.phone,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(11),
                      ],
                    ),
                    const Divider(indent: 14, endIndent: 14),
                    if (_mode == _LoginMode.code)
                      _codeField()
                    else
                      _passwordField(),
                  ],
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                _feedback(_error!, success: false),
              ],
              if (_hint != null) ...[
                const SizedBox(height: 8),
                _feedback(_hint!, success: true),
              ],
              const SizedBox(height: 18),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  GestureDetector(
                    onTap: () => setState(() {
                      _agreed = !_agreed;
                      if (_agreed) _error = null;
                    }),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: _agreed ? AppColors.accent : Colors.transparent,
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(
                          color: _agreed ? AppColors.accent : AppColors.ink3,
                          width: 1.4,
                        ),
                      ),
                      child: _agreed
                          ? const Icon(
                              Icons.check_rounded,
                              color: Colors.white,
                              size: 16,
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Text(
                          '登录前请阅读并同意',
                          style: TextStyle(color: AppColors.ink2, fontSize: 12),
                        ),
                        const SizedBox(height: 4),
                        _legalLink(LegalDocument.registration),
                        const Text(
                          '和',
                          style: TextStyle(color: AppColors.ink2, fontSize: 12),
                        ),
                        _legalLink(LegalDocument.privacy),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed: _loading ? null : _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: _agreed
                        ? AppColors.accent
                        : AppColors.ink3,
                  ),
                  child: _loading
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.arrow_circle_right_rounded, size: 19),
                            SizedBox(width: 8),
                            Text('登录'),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                style: TextButton.styleFrom(
                  minimumSize: const Size(double.infinity, 44),
                  foregroundColor: AppColors.ink2,
                ),
                child: const Text('先逛逛，稍后登录', style: TextStyle(fontSize: 12.5)),
              ),
              const SizedBox(height: 8),
              const Center(
                child: Text(
                  '认真选择，安心生活',
                  style: TextStyle(
                    color: AppColors.ink3,
                    fontSize: 11.5,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _modeButton(String text, _LoginMode mode) {
    final selected = _mode == mode;
    return GestureDetector(
      onTap: () => setState(() {
        _mode = mode;
        _error = null;
      }),
      child: Container(
        padding: const EdgeInsets.only(bottom: 7),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? AppColors.accent : Colors.transparent,
              width: 2.5,
            ),
          ),
        ),
        child: Text(
          text,
          style: TextStyle(
            color: selected ? AppColors.accent : AppColors.ink3,
            fontSize: 15,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _inputField({
    required IconData icon,
    required String hint,
    required TextEditingController controller,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
  }) {
    return SizedBox(
      height: 58,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(
          children: [
            Icon(icon, color: AppColors.ink3, size: 19),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: controller,
                keyboardType: keyboardType,
                inputFormatters: inputFormatters,
                style: const TextStyle(fontSize: 15),
                decoration: InputDecoration(hintText: hint),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _codeField() => SizedBox(
    height: 58,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          const Icon(Icons.lock_rounded, color: AppColors.ink3, size: 18),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: _code,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              decoration: const InputDecoration(hintText: '6 位验证码'),
              style: const TextStyle(fontSize: 15.5, letterSpacing: 2),
            ),
          ),
          TextButton(
            onPressed: _countdown > 0 || _sending ? null : _sendCode,
            child: Text(
              _countdown > 0 ? '$_countdown 秒' : '获取验证码',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _passwordField() => SizedBox(
    height: 58,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          const Icon(Icons.lock_rounded, color: AppColors.ink3, size: 18),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: _password,
              obscureText: !_showPassword,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              decoration: const InputDecoration(hintText: '请输入密码'),
              style: const TextStyle(fontSize: 15),
            ),
          ),
          IconButton(
            onPressed: () => setState(() => _showPassword = !_showPassword),
            icon: Icon(
              _showPassword
                  ? Icons.visibility_off_rounded
                  : Icons.visibility_rounded,
              color: AppColors.ink3,
              size: 20,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _feedback(String text, {required bool success}) {
    final color = success ? AppColors.success : AppColors.accent;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(
            success ? Icons.check_circle_rounded : Icons.error_outline_rounded,
            size: 16,
            color: color,
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(text, style: TextStyle(color: color, fontSize: 12.5)),
          ),
        ],
      ),
    );
  }

  Widget _legalLink(LegalDocument document) => GestureDetector(
    onTap: () => Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LegalDocumentScreen(document: document),
      ),
    ),
    child: Text(
      '《${document.title}》',
      style: const TextStyle(color: AppColors.accent, fontSize: 12),
    ),
  );
}
