import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../core/app_theme.dart';
import '../widgets/common.dart';

class WebViewScreen extends StatefulWidget {
  const WebViewScreen({super.key, required this.title, required this.url});
  final String title;
  final String url;

  @override
  State<WebViewScreen> createState() => _WebViewScreenState();
}

class _WebViewScreenState extends State<WebViewScreen> {
  late final WebViewController _controller;
  String _title = '';
  int _progress = 0;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _title = widget.title;
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFFFBFAF7))
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (value) {
            if (mounted) setState(() => _progress = value);
          },
          onPageFinished: (_) async {
            if (!mounted) return;
            setState(() {
              _progress = 100;
              _failed = false;
            });
            final title = await _controller.getTitle();
            if (mounted && title?.trim().isNotEmpty == true) {
              setState(() => _title = title!.trim());
            }
          },
          onWebResourceError: (error) {
            if (error.isForMainFrame == false) return;
            if (mounted) setState(() => _failed = true);
          },
          onNavigationRequest: (request) async {
            final uri = Uri.tryParse(request.url);
            if (uri == null) return NavigationDecision.prevent;
            if (const [
              'http',
              'https',
              'about',
              'data',
              'blob',
            ].contains(uri.scheme)) {
              return NavigationDecision.navigate;
            }
            if (const ['tel', 'mailto', 'sms'].contains(uri.scheme)) {
              await launchUrl(uri, mode: LaunchMode.externalApplication);
            }
            return NavigationDecision.prevent;
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.url));
  }

  void _reload() {
    setState(() {
      _failed = false;
      _progress = 0;
    });
    _controller.reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(leading: const AppBackButton(), title: Text(_title)),
      body: Stack(
        children: [
          if (!_failed) WebViewWidget(controller: _controller),
          if (_progress < 100 && !_failed)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: LinearProgressIndicator(
                value: _progress <= 0 ? null : _progress / 100,
                minHeight: 2,
                color: AppColors.accent,
                backgroundColor: Colors.transparent,
              ),
            ),
          if (_failed)
            EmptyState(
              icon: Icons.wifi_off_rounded,
              title: '页面加载失败',
              message: '请检查网络后重试。',
              actionText: '重新加载',
              onAction: _reload,
            ),
        ],
      ),
    );
  }
}

class HtmlWebViewScreen extends StatefulWidget {
  const HtmlWebViewScreen({super.key, required this.title, required this.html});

  final String title;
  final String html;

  @override
  State<HtmlWebViewScreen> createState() => _HtmlWebViewScreenState();
}

class _HtmlWebViewScreenState extends State<HtmlWebViewScreen> {
  late final WebViewController _controller;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.disabled)
      ..setBackgroundColor(const Color(0xFFFBFAF7))
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) async {
            final uri = Uri.tryParse(request.url);
            if (uri == null) return NavigationDecision.prevent;
            if (const ['http', 'https', 'mailto', 'tel'].contains(uri.scheme)) {
              await launchUrl(uri, mode: LaunchMode.externalApplication);
            }
            return NavigationDecision.prevent;
          },
        ),
      )
      ..loadHtmlString(widget.html);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(leading: const AppBackButton(), title: Text(widget.title)),
      body: WebViewWidget(controller: _controller),
    );
  }
}
