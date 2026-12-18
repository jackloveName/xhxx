import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../core/app_theme.dart';
import '../core/web_url.dart';
import '../services/uni_web_bridge.dart';
import '../widgets/common.dart';

class WebViewScreen extends StatefulWidget {
  const WebViewScreen({
    super.key,
    required this.title,
    required this.url,
    this.onUniMessage,
    this.showAppBar = true,
  });

  final String title;
  final String url;
  final FutureOr<bool> Function(Map<String, dynamic> payload)? onUniMessage;
  final bool showAppBar;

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
    _controller = WebViewController();
    unawaited(_initializeController());
  }

  Future<void> _initializeController() async {
    final controller = _controller;
    await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
    await controller.setBackgroundColor(const Color(0xFFFBFAF7));
    if (widget.onUniMessage != null) {
      await controller.addJavaScriptChannel(
        UniWebBridge.channelName,
        onMessageReceived: (message) {
          unawaited(_handleUniBridgeMessage(message.message));
        },
      );
    }
    await controller.setNavigationDelegate(
      NavigationDelegate(
        onPageStarted: (_) {
          if (widget.onUniMessage != null) {
            unawaited(_installUniBridge());
          }
        },
        onProgress: (value) {
          if (mounted) setState(() => _progress = value);
        },
        onPageFinished: (_) async {
          if (widget.onUniMessage != null) {
            unawaited(_installUniBridge());
          }
          if (mounted) {
            setState(() {
              _progress = 100;
              _failed = false;
            });
          }
          if (widget.showAppBar) {
            final title = await controller.getTitle();
            if (mounted && title?.trim().isNotEmpty == true) {
              setState(() => _title = title!.trim());
            }
          }
        },
        onWebResourceError: (error) {
          if (error.isForMainFrame == false) return;
          if (mounted) setState(() => _failed = true);
        },
        onNavigationRequest: (request) async {
          final rawUri = Uri.tryParse(request.url);
          if (rawUri != null &&
              const ['about', 'data', 'blob'].contains(rawUri.scheme)) {
            return NavigationDecision.navigate;
          }
          final webUri = WebUrl.tryParseHttp(request.url);
          if (webUri != null) {
            if (webUri.toString() != request.url) {
              await controller.loadRequest(webUri);
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          }
          if (rawUri != null &&
              const ['tel', 'mailto', 'sms'].contains(rawUri.scheme)) {
            await launchUrl(rawUri, mode: LaunchMode.externalApplication);
          }
          return NavigationDecision.prevent;
        },
      ),
    );
    final initialUri = WebUrl.tryParseHttp(widget.url);
    if (initialUri == null) {
      if (mounted) setState(() => _failed = true);
      return;
    }
    if (!mounted) return;
    await controller.loadRequest(initialUri);
  }

  Future<void> _installUniBridge() async {
    try {
      await _controller.runJavaScript(UniWebBridge.compatibilityScript);
    } catch (_) {
      // The bridge is injected again after page load.
    }
  }

  Future<void> _handleUniBridgeMessage(String rawMessage) async {
    final callback = widget.onUniMessage;
    if (callback == null) return;
    final payload = UniWebBridge.parseMessage(rawMessage);
    if (payload == null) return;
    try {
      final shouldReload = await callback(payload);
      if (shouldReload && mounted) {
        setState(() {
          _failed = false;
          _progress = 0;
        });
        await _controller.reload();
      }
    } catch (error) {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('操作失败'),
          content: Text('$error'),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('知道了'),
            ),
          ],
        ),
      );
    }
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
    final content = Stack(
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
    );
    return Scaffold(
      appBar: widget.showAppBar
          ? AppBar(leading: const AppBackButton(), title: Text(_title))
          : null,
      body: widget.showAppBar
          ? content
          : ColoredBox(
              color: Colors.white,
              child: Padding(
                padding: EdgeInsets.only(
                  top: MediaQuery.paddingOf(context).top,
                ),
                child: content,
              ),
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
            final webUri = WebUrl.tryParseHttp(request.url);
            if (webUri != null) {
              await launchUrl(webUri, mode: LaunchMode.externalApplication);
              return NavigationDecision.prevent;
            }
            final uri = Uri.tryParse(request.url);
            if (uri != null && const ['mailto', 'tel'].contains(uri.scheme)) {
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
