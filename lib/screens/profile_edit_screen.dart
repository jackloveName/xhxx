import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../services/mall_api.dart';
import '../stores/session_store.dart';
import '../widgets/common.dart';

class ProfileEditScreen extends StatefulWidget {
  const ProfileEditScreen({super.key});
  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> {
  final _api = MallApi();
  final _nickname = TextEditingController();
  final _picker = ImagePicker();
  String? _avatarPath;
  File? _avatarFile;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final profile = context.read<SessionStore>().profile;
    _nickname.text = profile?.nickName ?? '';
    _avatarPath = profile?.avatarPath;
  }

  @override
  void dispose() {
    _nickname.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    try {
      final file = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 900,
        maxHeight: 900,
        imageQuality: 82,
      );
      if (file != null && mounted) {
        setState(() => _avatarFile = File(file.path));
      }
    } catch (error) {
      if (mounted) showAppMessage(context, error.toString());
    }
  }

  Future<void> _save() async {
    final nickname = _nickname.text.trim();
    if (nickname.isEmpty) {
      showAppMessage(context, '昵称不能为空');
      return;
    }
    if (nickname.length > 20) {
      showAppMessage(context, '昵称最多 20 个字符');
      return;
    }
    setState(() => _saving = true);
    try {
      var finalPic = _avatarPath;
      if (_avatarFile != null) {
        final bytes = await _avatarFile!.readAsBytes();
        finalPic = await _api.uploadAvatar(
          bytes,
          'avatar-${DateTime.now().millisecondsSinceEpoch}.jpg',
        );
      }
      await _api.updateUserInfo(nickName: nickname, pic: finalPic);
      if (!mounted) return;
      await context.read<SessionStore>().patchProfile(
        nickName: nickname,
        pic: finalPic,
      );
      if (!mounted) return;
      await context.read<SessionStore>().refreshProfile(fresh: true);
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) showAppMessage(context, error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<SessionStore>().profile;
    return Scaffold(
      appBar: AppBar(
        leading: AppBackButton(onPressed: () => Navigator.pop(context)),
        title: const Text('编辑资料'),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('保存', style: TextStyle(color: AppColors.accent)),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: GestureDetector(
              onTap: _pickAvatar,
              child: Column(
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      SizedBox(
                        width: 88,
                        height: 88,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            ClipOval(
                              child: _avatarFile != null
                                  ? Image.file(
                                      _avatarFile!,
                                      fit: BoxFit.cover,
                                      width: 88,
                                      height: 88,
                                    )
                                  : _avatarPath != null
                                  ? AppNetworkImage(
                                      url: _avatarPath,
                                      fit: BoxFit.cover,
                                      width: 88,
                                      height: 88,
                                    )
                                  : const ColoredBox(color: Colors.white),
                            ),
                            if (_avatarFile == null && _avatarPath == null)
                              Center(
                                child: Text(
                                  (profile?.displayName ?? '心').substring(0, 1),
                                  style: const TextStyle(
                                    color: AppColors.accent,
                                    fontSize: 28,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            DecoratedBox(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.accent.withValues(
                                    alpha: 0.45,
                                  ),
                                  width: 2,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Positioned(
                        right: -1,
                        bottom: -1,
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: const BoxDecoration(
                            color: AppColors.accent,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.photo_camera_rounded,
                            color: Colors.white,
                            size: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    '点击更换头像',
                    style: TextStyle(
                      color: AppColors.accent,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),
          SurfaceCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SizedBox(
                  height: 54,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(
                      children: [
                        const SizedBox(
                          width: 48,
                          child: Text(
                            '昵称',
                            style: TextStyle(
                              color: AppColors.ink2,
                              fontSize: 14,
                            ),
                          ),
                        ),
                        Expanded(
                          child: TextField(
                            controller: _nickname,
                            maxLength: 20,
                            decoration: const InputDecoration(
                              hintText: '请输入昵称',
                              counterText: '',
                            ),
                            style: const TextStyle(fontSize: 15),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const Divider(indent: 14),
                SizedBox(
                  height: 54,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(
                      children: [
                        const Text(
                          '手机号',
                          style: TextStyle(color: AppColors.ink2, fontSize: 14),
                        ),
                        const Spacer(),
                        Text(
                          maskMobile(profile?.mobile),
                          style: const TextStyle(
                            color: AppColors.ink3,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            '头像和昵称会同步展示在客服会话与订单页。',
            style: TextStyle(color: AppColors.ink3, fontSize: 11.5),
          ),
        ],
      ),
    );
  }
}
