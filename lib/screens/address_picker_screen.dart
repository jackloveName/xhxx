import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/models.dart';
import '../services/mall_api.dart';
import '../widgets/common.dart';
import 'address_edit_screen.dart';

class AddressPickerScreen extends StatefulWidget {
  const AddressPickerScreen({super.key, this.selectedAddressId});

  final int? selectedAddressId;

  @override
  State<AddressPickerScreen> createState() => _AddressPickerScreenState();
}

class _AddressPickerScreenState extends State<AddressPickerScreen> {
  final _api = MallApi();
  List<Address> _addresses = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<List<Address>?> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final addresses = await _api.addresses();
      if (!mounted) return null;
      setState(() {
        _addresses = addresses;
        _loading = false;
      });
      return addresses;
    } catch (error) {
      if (!mounted) return null;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
      return null;
    }
  }

  Future<void> _addAddress() async {
    final previousIDs = _addresses
        .map((item) => item.id)
        .whereType<int>()
        .toSet();
    final saved = await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => const AddressEditScreen()));
    if (!mounted || saved != true) {
      if (mounted) await _load();
      return;
    }
    final addresses = await _load();
    if (!mounted || addresses == null) return;
    final added = addresses
        .where((item) => item.id != null && !previousIDs.contains(item.id))
        .firstOrNull;
    if (added != null && mounted) Navigator.pop(context, added);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Text('选择收货地址'),
        actions: [
          TextButton(
            onPressed: _addAddress,
            child: const Text(
              '新增地址',
              style: TextStyle(color: AppColors.accent),
            ),
          ),
        ],
      ),
      body: _content(),
    );
  }

  Widget _content() {
    if (_loading && _addresses.isEmpty) return const LoadingView();
    if (_error != null && _addresses.isEmpty) {
      return EmptyState(
        icon: Icons.wifi_off_rounded,
        title: '地址加载失败',
        message: _error!,
        actionText: '重试',
        onAction: _load,
      );
    }
    if (_addresses.isEmpty) return _emptyState();
    return RefreshIndicator(
      onRefresh: _load,
      color: AppColors.accent,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(vertical: 6),
        itemCount: _addresses.length,
        separatorBuilder: (_, _) =>
            const Divider(height: 1, indent: 16, endIndent: 16),
        itemBuilder: (context, index) => _addressRow(_addresses[index]),
      ),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.location_on_outlined,
              color: AppColors.accent,
              size: 34,
            ),
            const SizedBox(height: 14),
            const Text(
              '还没有收货地址',
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 15,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              '在这里添加地址后会直接用于当前订单。',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.ink3, fontSize: 12.5),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 44,
              child: FilledButton(
                onPressed: _addAddress,
                child: const Text('新增收货地址'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _addressRow(Address address) {
    return InkWell(
      onTap: () => Navigator.pop(context, address),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          address.consignee ?? '-',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.ink,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        address.mobile ?? '',
                        style: const TextStyle(
                          color: AppColors.ink2,
                          fontSize: 12.5,
                        ),
                      ),
                      if (address.isDefault) ...[
                        const SizedBox(width: 7),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.accent.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Text(
                            '默认',
                            style: TextStyle(
                              color: AppColors.accent,
                              fontSize: 10,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    address.fullAddress,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.ink3,
                      fontSize: 12.5,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
            if (address.id == widget.selectedAddressId)
              const Padding(
                padding: EdgeInsets.only(left: 10, top: 3),
                child: Icon(
                  Icons.check_circle_rounded,
                  color: AppColors.accent,
                  size: 21,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

extension<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
