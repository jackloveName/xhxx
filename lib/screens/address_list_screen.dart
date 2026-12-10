import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/models.dart';
import '../services/mall_api.dart';
import '../widgets/common.dart';
import 'address_edit_screen.dart';

class AddressListScreen extends StatefulWidget {
  const AddressListScreen({
    super.key,
    this.selectionMode = false,
    this.selectedAddressId,
  });
  final bool selectionMode;
  final int? selectedAddressId;

  @override
  State<AddressListScreen> createState() => _AddressListScreenState();
}

class _AddressListScreenState extends State<AddressListScreen> {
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
      final list = await _api.addresses();
      if (!mounted) return null;
      setState(() {
        _addresses = list;
        _loading = false;
      });
      return list;
    } catch (error) {
      if (!mounted) return null;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
      return null;
    }
  }

  Future<void> _edit([Address? address]) async {
    final existingIds = _addresses
        .map((item) => item.id)
        .whereType<int>()
        .toSet();
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => AddressEditScreen(address: address)),
    );
    if (!mounted) return;
    final addresses = await _load();
    if (!mounted ||
        !widget.selectionMode ||
        address != null ||
        saved != true ||
        addresses == null) {
      return;
    }
    final added = addresses
        .where((item) => item.id != null && !existingIds.contains(item.id))
        .firstOrNull;
    if (added != null && mounted) Navigator.pop(context, added);
  }

  Future<void> _delete(Address address) async {
    if (address.id == null) return;
    final confirmed = await confirmAction(
      context,
      title: '删除地址',
      message: '确定删除这个收货地址吗？',
      confirmText: '删除',
      destructive: true,
    );
    if (!confirmed) return;
    try {
      await _api.deleteAddress(address.id!);
      await _load();
    } catch (error) {
      if (mounted) showAppMessage(context, error.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.selectionMode) return _selectionPage();
    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: Text(widget.selectionMode ? '选择收货地址' : '收货地址'),
        actions: [
          TextButton(
            onPressed: () => _edit(),
            child: const Text('新增', style: TextStyle(color: AppColors.accent)),
          ),
        ],
      ),
      body: _loading
          ? const LoadingView()
          : _error != null && _addresses.isEmpty
          ? EmptyState(
              icon: Icons.wifi_off_rounded,
              title: '地址加载失败',
              message: _error!,
              actionText: '重试',
              onAction: _load,
            )
          : _addresses.isEmpty
          ? EmptyState(
              icon: Icons.location_on_outlined,
              title: '还没有收货地址',
              message: '添加一个地址，下单时可以直接使用。',
              actionText: '新增地址',
              onAction: () => _edit(),
            )
          : RefreshIndicator(
              onRefresh: _load,
              color: AppColors.accent,
              child: ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: _addresses.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final address = _addresses[index];
                  return GestureDetector(
                    onTap: widget.selectionMode
                        ? () => Navigator.pop(context, address)
                        : null,
                    child: SurfaceCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                address.consignee ?? '-',
                                style: const TextStyle(
                                  color: AppColors.ink,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(width: 9),
                              Text(
                                address.mobile ?? '',
                                style: const TextStyle(
                                  color: AppColors.ink2,
                                  fontSize: 13,
                                ),
                              ),
                              const Spacer(),
                              if (widget.selectionMode &&
                                  address.id == widget.selectedAddressId) ...[
                                const Icon(
                                  Icons.check_circle_rounded,
                                  color: AppColors.accent,
                                  size: 21,
                                ),
                                const SizedBox(width: 7),
                              ],
                              if (address.isDefault)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.accent.withValues(
                                      alpha: 0.1,
                                    ),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  child: const Text(
                                    '默认',
                                    style: TextStyle(
                                      color: AppColors.accent,
                                      fontSize: 10.5,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 7),
                          Text(
                            address.fullAddress,
                            style: const TextStyle(
                              color: AppColors.ink2,
                              fontSize: 13,
                              height: 1.55,
                            ),
                          ),
                          if (!widget.selectionMode) ...[
                            const SizedBox(height: 5),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                TextButton(
                                  onPressed: () => _edit(address),
                                  child: const Text('编辑'),
                                ),
                                TextButton(
                                  onPressed: () => _delete(address),
                                  style: TextButton.styleFrom(
                                    foregroundColor: AppColors.ink3,
                                  ),
                                  child: const Text('删除'),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }

  Widget _selectionPage() {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Text('选择收货地址'),
        actions: [
          TextButton(
            onPressed: () => _edit(),
            child: const Text(
              '新增地址',
              style: TextStyle(color: AppColors.accent),
            ),
          ),
        ],
      ),
      body: _loading
          ? const LoadingView()
          : _error != null && _addresses.isEmpty
          ? EmptyState(
              icon: Icons.wifi_off_rounded,
              title: '地址加载失败',
              message: _error!,
              actionText: '重试',
              onAction: _load,
            )
          : _addresses.isEmpty
          ? Center(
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
                        onPressed: () => _edit(),
                        child: const Text('新增收货地址'),
                      ),
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: _load,
              color: AppColors.accent,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(vertical: 6),
                itemCount: _addresses.length,
                separatorBuilder: (_, _) =>
                    const Divider(height: 1, indent: 16, endIndent: 16),
                itemBuilder: (context, index) {
                  final address = _addresses[index];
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
                                          color: AppColors.accent.withValues(
                                            alpha: 0.1,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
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
                },
              ),
            ),
    );
  }
}

extension<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
