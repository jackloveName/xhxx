import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/web_url.dart';
import '../services/borrow_contact_flow.dart';
import '../services/uni_web_bridge.dart';
import '../stores/borrow_store.dart';
import '../stores/session_store.dart';
import '../widgets/contact_permission_dialog.dart';
import 'webview_screen.dart';

class BorrowAgreementScreen extends StatefulWidget {
  const BorrowAgreementScreen({
    super.key,
    required this.serviceUri,
    required this.enableUniBridge,
    required this.showAppBar,
  });

  final Uri serviceUri;
  final bool enableUniBridge;
  final bool showAppBar;

  @override
  State<BorrowAgreementScreen> createState() => _BorrowAgreementScreenState();
}

class _BorrowAgreementScreenState extends State<BorrowAgreementScreen> {
  BorrowContactFlow? _contactFlow;
  bool _handlingUniContact = false;
  bool _openingThirdParty = false;

  @override
  void dispose() {
    _contactFlow?.cancel();
    super.dispose();
  }

  Future<bool> _handleUniMessage(Map<String, dynamic> payload) async {
    if (!widget.enableUniBridge || !mounted) return false;
    if (UniWebBridge.thirdPartyTarget(payload) != null) {
      await _openThirdParty(payload);
      return false;
    }
    final requirement = UniWebBridge.contactRequirement(payload);
    if (requirement == null || requirement == 1) return false;
    if (_handlingUniContact) return false;

    _handlingUniContact = true;
    final flow = BorrowContactFlow(
      session: context.read<SessionStore>(),
      borrow: context.read<BorrowStore>(),
      showPermissionReminder: () =>
          ContactPermissionDialog.showAndOpenSettings(context),
    );
    _contactFlow = flow;
    try {
      final result = await flow.handleUniRequirement(requirement);
      if (!mounted) return false;
      return result == BorrowContactFlowResult.uploaded;
    } catch (error) {
      if (mounted) await _showContactError(error);
      return false;
    } finally {
      if (identical(_contactFlow, flow)) _contactFlow = null;
      _handlingUniContact = false;
    }
  }

  Future<void> _openThirdParty(Map<String, dynamic> payload) async {
    if (_openingThirdParty || !mounted) return;
    final target = UniWebBridge.thirdPartyTarget(payload);
    final uri = WebUrl.tryParseHttp(target);
    if (uri == null) {
      _showMessage('链接地址无效');
      return;
    }

    _openingThirdParty = true;
    try {
      if (WebUrl.isExternalResource(target) ||
          WebUrl.isExternalResource(uri.toString())) {
        final launched = await launchUrl(
          uri,
          mode: LaunchMode.externalApplication,
        );
        if (!launched && mounted) _showMessage('无法打开外部链接');
        return;
      }
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => WebViewScreen(title: '服务详情', url: uri.toString()),
        ),
      );
    } finally {
      _openingThirdParty = false;
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _showContactError(Object error) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('通讯录处理失败'),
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

  @override
  Widget build(BuildContext context) {
    return WebViewScreen(
      title: '心选借款服务',
      url: widget.serviceUri.toString(),
      onUniMessage: widget.enableUniBridge ? _handleUniMessage : null,
      showAppBar: widget.showAppBar,
    );
  }
}
