import 'package:flutter/material.dart';

import '../services/api_client.dart';
import '../services/mall_api.dart';
import '../widgets/common.dart';
import 'webview_screen.dart';

enum LegalDocument {
  registration('用户注册协议', 'XSW_REGISTER_PROTOC'),
  privacy('隐私政策', 'XSW_PRIVACY_PROTOC');

  const LegalDocument(this.title, this.configKey);
  final String title;
  final String configKey;
}

class LegalDocumentScreen extends StatefulWidget {
  const LegalDocumentScreen({super.key, required this.document});
  final LegalDocument document;

  @override
  State<LegalDocumentScreen> createState() => _LegalDocumentScreenState();
}

class _LegalDocumentScreenState extends State<LegalDocumentScreen> {
  final _api = MallApi();
  bool _loading = true;
  String? _error;
  String? _html;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      var html = await _api.legalDocument(widget.document.configKey);
      html = html
          .replaceFirst(
            RegExp(
              r'^\s*<h1[^>]*>.*?</h1>\s*',
              caseSensitive: false,
              dotAll: true,
            ),
            '',
          )
          .replaceAll(r'${name}', '贵州鑫旺谷网络科技有限公司')
          .replaceAll(r'${email}', 'zjwzpgc@outlook.com')
          .replaceAll('心选工坊', '小花心选');
      if (html.trim().isEmpty) {
        throw const ApiException(message: '协议内容为空');
      }
      if (!mounted) return;
      setState(() {
        _html = _styled(html);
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

  String _styled(String body) => '''
<!doctype html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1">
<style>
*{box-sizing:border-box}html,body{margin:0;padding:0;background:#FBFAF7;color:#6E6E73;
font:15px sans-serif;line-height:1.78;word-break:break-word}body{padding:20px 20px 48px}
h1,h2,h3{color:#17171A;line-height:1.4;margin:1.45em 0 .65em}h1{font-size:24px}
h2{color:#C2410C;font-size:18px;padding-bottom:8px;border-bottom:1px solid #EDEDF0}
h3{font-size:16px}p{margin:.7em 0}ol,ul{margin:.7em 0;padding-left:1.45em}
li{margin:.35em 0}strong{color:#17171A}code{color:#17171A;background:#fff;border:1px solid #EDEDF0;
border-radius:5px;padding:1px 4px}a{color:#C2410C}blockquote{margin:1em 0;padding:10px 14px;
background:#fff;border-left:3px solid #C2410C;border-radius:0 8px 8px 0}
table{width:100%;border-collapse:collapse}th,td{padding:7px;border:1px solid #EDEDF0;text-align:left}
</style></head><body>$body</body></html>''';

  @override
  Widget build(BuildContext context) {
    if (_html != null) {
      return HtmlWebViewScreen(title: widget.document.title, html: _html!);
    }
    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: Text(widget.document.title),
      ),
      body: _loading
          ? const LoadingView(label: '正在加载协议内容')
          : EmptyState(
              icon: Icons.wifi_off_rounded,
              title: '协议加载失败',
              message: _error ?? '请稍后重试',
              actionText: '重试',
              onAction: _load,
            ),
    );
  }
}
