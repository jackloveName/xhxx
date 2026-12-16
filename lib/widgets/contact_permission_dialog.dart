import 'dart:async';

import 'package:flutter/material.dart';

import '../services/contacts_service.dart';

abstract final class ContactPermissionDialog {
  static Future<void> showAndOpenSettings(BuildContext context) async {
    if (!context.mounted) return;
    final shouldOpenSettings = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: const Text('请开启通讯录权限'),
          content: const Text('请前往系统设置开启通讯录权限，授权成功后才能继续使用服务。'),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('去修改系统权限'),
            ),
          ],
        ),
      ),
    );
    if (shouldOpenSettings != true) return;

    final returned = Completer<void>();
    var leftApp = false;
    late final AppLifecycleListener listener;
    listener = AppLifecycleListener(
      onPause: () {
        leftApp = true;
      },
      onResume: () {
        if (leftApp && !returned.isCompleted) returned.complete();
      },
    );
    try {
      final launched = await ContactsService.openAppSettings();
      if (!launched) return;
      await returned.future;
    } finally {
      listener.dispose();
    }
  }
}
