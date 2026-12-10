import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/models.dart';
import '../services/mall_api.dart';
import '../widgets/common.dart';
import 'product_detail_screen.dart';

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});
  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  final _api = MallApi();
  List<FavoriteItem> _items = const [];
  final Set<int> _failedImageIds = {};
  bool _loading = true;
  String? _error;

  List<FavoriteItem> get _visibleItems =>
      _items.where((item) => !_failedImageIds.contains(item.id)).toList();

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
      final items = await _api.favorites();
      if (!mounted) return;
      setState(() {
        _items = items;
        _failedImageIds.clear();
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

  Future<void> _remove(FavoriteItem item) async {
    try {
      await _api.uncollect(item.id);
      if (mounted) {
        setState(() => _items = _items.where((e) => e.id != item.id).toList());
      }
    } catch (error) {
      if (mounted) showAppMessage(context, error.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(leading: const AppBackButton(), title: const Text('我的收藏')),
      body: _loading && _items.isEmpty
          ? const LoadingView()
          : _error != null && _items.isEmpty
          ? EmptyState(
              icon: Icons.wifi_off_rounded,
              title: '收藏加载失败',
              message: _error!,
              actionText: '重试',
              onAction: _load,
            )
          : _visibleItems.isEmpty
          ? const EmptyState(
              icon: Icons.favorite_border_rounded,
              title: '还没有收藏',
              message: '在商品详情页点「收藏」，之后可以在这里找到。',
            )
          : RefreshIndicator(
              onRefresh: _load,
              color: AppColors.accent,
              child: GridView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: _visibleItems.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 18,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.62,
                ),
                itemBuilder: (context, index) {
                  final item = _visibleItems[index];
                  return Stack(
                    children: [
                      ProductCard(
                        spu: item.asSpu,
                        onImageFailure: () => _markImageFailed(item.id),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                ProductDetailScreen(spu: item.asSpu),
                          ),
                        ),
                      ),
                      Positioned(
                        right: 6,
                        top: 6,
                        child: Material(
                          color: Colors.white.withValues(alpha: 0.86),
                          shape: const CircleBorder(),
                          child: IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: () => _remove(item),
                            icon: const Icon(
                              Icons.favorite_rounded,
                              color: AppColors.accent,
                              size: 19,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
    );
  }

  void _markImageFailed(int id) {
    if (!mounted || !_failedImageIds.add(id)) return;
    setState(() {});
  }
}
