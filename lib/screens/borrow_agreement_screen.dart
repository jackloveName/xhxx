import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/api_client.dart';
import '../services/mall_api.dart';
import '../stores/session_store.dart';
import '../widgets/common.dart';
import 'webview_screen.dart';

class BorrowAgreementScreen extends StatefulWidget {
  const BorrowAgreementScreen({super.key});
  @override
  State<BorrowAgreementScreen> createState() => _BorrowAgreementScreenState();
}

class _BorrowAgreementScreenState extends State<BorrowAgreementScreen> {
  final _api = MallApi();
  Uri? _uri;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!context.read<SessionStore>().borrowEnabled) {
      Navigator.pop(context);
      return;
    }
    try {
      final uri = await _api.borrowAgreementUri();
      if (!mounted) return;
      if (uri == null) {
        throw const ApiException(message: '服务入口暂不可用，请稍后再试');
      }
      setState(() {
        _uri = uri;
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
    if (_uri != null) {
      return WebViewScreen(title: '心选借款服务', url: _uri.toString());
    }
    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Text('心选借款服务'),
      ),
      body: _loading
          ? const LoadingView(label: '正在打开服务')
          : EmptyState(
              icon: Icons.link_off_rounded,
              title: '服务入口暂不可用',
              message: _error ?? '请稍后再试',
              actionText: '重新加载',
              onAction: _load,
            ),
    );
  }
}
