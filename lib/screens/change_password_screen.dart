import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../services/mall_api.dart';
import '../stores/session_store.dart';
import '../widgets/common.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});
  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _api = MallApi();
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  int _countdown = 0;
  bool _sending = false;
  bool _saving = false;
  Timer? _timer;

  String get _mobile =>
      context.read<SessionStore>().profile?.mobile?.replaceAll(' ', '') ?? '';

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  bool _validPassword(String value) {
    if (value.length < 8 || value.length > 20) return false;
    if (!RegExp(r'^[\x21-\x7E]+$').hasMatch(value)) return false;
    return RegExp(r'[A-Za-z]').hasMatch(value) &&
        RegExp(r'\d').hasMatch(value) &&
        RegExp(r'[^A-Za-z0-9]').hasMatch(value);
  }

  Future<void> _sendCode() async {
    if (!RegExp(r'^1\d{10}$').hasMatch(_mobile)) {
      showAppMessage(context, '未绑定有效手机号');
      return;
    }
    setState(() => _sending = true);
    try {
      await _api.sendLoginCode(_mobile);
      if (!mounted) return;
      setState(() => _countdown = 60);
      _timer?.cancel();
      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted || _countdown <= 1) {
          timer.cancel();
          if (mounted) setState(() => _countdown = 0);
          return;
        }
        setState(() => _countdown--);
      });
      if (mounted) showAppMessage(context, '验证码已发送');
    } catch (error) {
      if (mounted) showAppMessage(context, error.toString());
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _submit() async {
    if (!RegExp(r'^1\d{10}$').hasMatch(_mobile)) {
      showAppMessage(context, '未绑定有效手机号');
      return;
    }
    if (_code.text.length != 6) {
      showAppMessage(context, '请输入 6 位验证码');
      return;
    }
    if (!_validPassword(_password.text)) {
      showAppMessage(context, '密码由字母、数字和特殊符号三种字符组成 8–20 位半角字符');
      return;
    }
    if (_password.text != _confirm.text) {
      showAppMessage(context, '两次输入的密码不一致');
      return;
    }
    setState(() => _saving = true);
    try {
      final flag = await _api.checkUpdatePasswordCode(_mobile, _code.text);
      await _api.resetPassword(_mobile, _password.text, flag);
      if (!mounted) return;
      await context.read<SessionStore>().signOut();
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) showAppMessage(context, error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(leading: const AppBackButton(), title: const Text('修改密码')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            '通过手机号验证后设置新密码，修改成功需要重新登录。',
            style: TextStyle(color: AppColors.ink2, fontSize: 12.5),
          ),
          const SizedBox(height: 14),
          SurfaceCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _field('手机号', Text(_mobile.isEmpty ? '未绑定手机号' : _mobile)),
                const Divider(indent: 14),
                _field(
                  '验证码',
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _code,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(6),
                          ],
                          decoration: const InputDecoration(hintText: '6 位验证码'),
                        ),
                      ),
                      TextButton(
                        onPressed: _countdown > 0 || _sending
                            ? null
                            : _sendCode,
                        child: Text(
                          _countdown > 0 ? '${_countdown}s' : '获取验证码',
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(indent: 14),
                _field(
                  '新密码',
                  TextField(
                    controller: _password,
                    obscureText: true,
                    inputFormatters: [
                      FilteringTextInputFormatter.deny(RegExp(r'\s')),
                      LengthLimitingTextInputFormatter(20),
                    ],
                    decoration: const InputDecoration(
                      hintText: '8–20 位，含字母、数字和符号',
                    ),
                  ),
                ),
                const Divider(indent: 14),
                _field(
                  '确认密码',
                  TextField(
                    controller: _confirm,
                    obscureText: true,
                    inputFormatters: [
                      FilteringTextInputFormatter.deny(RegExp(r'\s')),
                      LengthLimitingTextInputFormatter(20),
                    ],
                    decoration: const InputDecoration(hintText: '再次输入新密码'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            '密码由字母、数字和特殊符号三种字符组成 8–20 位半角字符，区分大小写',
            style: TextStyle(color: AppColors.ink3, fontSize: 11.5),
          ),
          const SizedBox(height: 22),
          SizedBox(
            height: 50,
            child: FilledButton(
              onPressed: _saving ? null : _submit,
              child: _saving
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Text('确认修改'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _field(String label, Widget child) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 54),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          SizedBox(
            width: 66,
            child: Text(
              label,
              style: const TextStyle(color: AppColors.ink2, fontSize: 14),
            ),
          ),
          Expanded(child: child),
        ],
      ),
    ),
  );
}
