import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../core/json_utils.dart';
import '../models/models.dart';
import '../services/mall_api.dart';
import '../stores/app_config_store.dart';
import '../stores/cart_store.dart';
import '../stores/session_store.dart';
import '../widgets/common.dart';
import 'login_screen.dart';
import 'sku_sheet.dart';
import 'webview_screen.dart';

class ProductDetailScreen extends StatefulWidget {
  const ProductDetailScreen({super.key, required this.spu});
  final Spu spu;

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  final _api = MallApi();
  ProductDetail? _detail;
  List<Spu> _recommendations = const [];
  final Set<int> _failedRecommendationIds = {};
  bool _loading = true;
  bool _favorite = false;
  String? _error;

  List<Spu> get _visibleRecommendations => _recommendations
      .where((item) => !_failedRecommendationIds.contains(item.id))
      .toList();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      var detail = await _api.productDetail(widget.spu.id);
      try {
        final live = await _api.skus(widget.spu.id);
        detail = detail.mergeLiveSkus(live);
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _loading = false;
      });
      _loadFavorite();
      _loadRecommendations(detail.categoryId);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  Future<void> _loadFavorite() async {
    final session = context.read<SessionStore>();
    if (!session.isLoggedIn) return;
    try {
      final favorite = await _api.isCollected(widget.spu.id);
      if (mounted) setState(() => _favorite = favorite);
    } catch (_) {}
  }

  Future<void> _loadRecommendations(int? categoryId) async {
    if (categoryId == null) return;
    try {
      final data = await _api.search(
        page: 1,
        pageSize: 8,
        primaryCategoryId: categoryId,
      );
      final list = data.spus.where((item) => item.id != widget.spu.id).toList()
        ..shuffle();
      list.sort((a, b) {
        if (a.available == b.available) return 0;
        return a.available ? -1 : 1;
      });
      if (mounted) {
        setState(() {
          _recommendations = list.take(4).toList();
          _failedRecommendationIds.clear();
        });
      }
    } catch (_) {}
  }

  Future<bool> _requireLogin() async {
    if (context.read<SessionStore>().isLoggedIn) return true;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const LoginScreen(showBack: true)),
    );
    return mounted && context.read<SessionStore>().isLoggedIn;
  }

  Future<void> _openPicker({required bool buyNow}) async {
    if (!await _requireLogin()) return;
    if (!mounted) return;
    final detail = _detail;
    if (detail == null) {
      showAppMessage(context, '详情还在加载');
      return;
    }
    if (!detail.hasAvailableSku && detail.skus.isNotEmpty) {
      showAppMessage(context, '该商品暂时缺货');
      return;
    }
    if (!mounted) return;
    final result = await showModalBottomSheet<SkuSelection>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.82,
        ),
        child: SkuSheet(detail: detail, buyNow: buyNow),
      ),
    );
    if (result == null || !mounted) return;
    try {
      await context.read<CartStore>().add(
        spuId: detail.id,
        skuId: result.skuId,
        count: result.count,
      );
      if (!mounted) return;
      if (buyNow) {
        Navigator.of(context).popUntil((route) => route.isFirst);
        showAppMessage(context, '已加入购物车，请在购物车结算');
      } else {
        showAppMessage(context, '已加入购物车');
      }
    } catch (error) {
      if (mounted) showAppMessage(context, error.toString());
    }
  }

  Future<void> _toggleFavorite() async {
    if (!await _requireLogin()) return;
    try {
      if (_favorite) {
        await _api.uncollect(widget.spu.id);
        if (mounted) setState(() => _favorite = false);
        if (mounted) showAppMessage(context, '已取消收藏');
      } else {
        final result = await _api.toggleCollection(widget.spu.id);
        if (mounted) setState(() => _favorite = result);
        if (mounted) showAppMessage(context, result ? '已收藏' : '收藏失败');
      }
    } catch (error) {
      if (mounted) showAppMessage(context, error.toString());
    }
  }

  Future<void> _openService() async {
    final config = context.read<AppConfigStore>();
    if (config.serviceUrl == null) {
      showAppMessage(context, '客服会话暂未配置，可稍后再试');
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => WebViewScreen(title: '专属客服', url: config.serviceUrl!),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final detail = _detail;
    final gallery =
        detail?.gallery ?? [if (widget.spu.image != null) widget.spu.image!];
    final soldOut =
        detail != null && detail.skus.isNotEmpty && !detail.hasAvailableSku;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: _loading && detail == null
          ? const SafeArea(child: LoadingView(label: '正在加载商品'))
          : _error != null && detail == null
          ? SafeArea(
              child: EmptyState(
                icon: Icons.wifi_off_rounded,
                title: '商品加载失败',
                message: _error!,
                actionText: '重试',
                onAction: _load,
              ),
            )
          : CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: _Gallery(
                    images: gallery,
                    onBack: () => Navigator.pop(context),
                  ),
                ),
                SliverToBoxAdapter(child: _priceBlock(detail)),
                SliverToBoxAdapter(child: _serviceRow()),
                SliverToBoxAdapter(child: _options(detail)),
                if (detail?.detailText.isNotEmpty == true ||
                    detail?.detailImages.isNotEmpty == true)
                  SliverToBoxAdapter(child: _detailSection(detail!)),
                if (_visibleRecommendations.isNotEmpty)
                  SliverToBoxAdapter(child: _recommendationsBlock()),
                const SliverToBoxAdapter(child: SizedBox(height: 92)),
              ],
            ),
      bottomNavigationBar: detail == null ? null : _bottomBar(soldOut: soldOut),
    );
  }

  Widget _priceBlock(ProductDetail? detail) {
    final price = detail?.price ?? widget.spu.price;
    final market = detail?.marketPrice ?? widget.spu.marketPrice;
    final stock = detail?.stockText ?? (widget.spu.available ? '有货' : '缺货');
    final sold = detail?.saleNum ?? widget.spu.saleNum;
    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              if (price != null)
                Text.rich(
                  TextSpan(
                    children: [
                      const TextSpan(text: '¥', style: TextStyle(fontSize: 14)),
                      TextSpan(
                        text: money(price),
                        style: const TextStyle(fontSize: 30),
                      ),
                    ],
                  ),
                  style: const TextStyle(
                    color: AppColors.accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              if (market != null &&
                  market > (price ?? 0) &&
                  (detail?.hasDiscount ?? false)) ...[
                const SizedBox(width: 8),
                Text(
                  '¥${money(market)}',
                  style: const TextStyle(
                    color: AppColors.ink3,
                    fontSize: 13,
                    decoration: TextDecoration.lineThrough,
                  ),
                ),
              ],
              const Spacer(),
              Text(
                '已售 $sold · ${stock == '缺货'
                    ? '暂时缺货'
                    : stock == '有货'
                    ? '有货'
                    : '库存 $stock'}',
                style: TextStyle(
                  color: stock == '缺货' ? AppColors.accent : AppColors.ink3,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            detail?.name ?? widget.spu.name,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 20,
              height: 1.4,
              fontWeight: FontWeight.w600,
            ),
          ),
          if ((detail?.sellingPoint ?? widget.spu.sellingPoint)?.isNotEmpty ==
              true) ...[
            const SizedBox(height: 7),
            Text(
              detail?.sellingPoint ?? widget.spu.sellingPoint!,
              style: const TextStyle(
                color: AppColors.ink2,
                fontSize: 14,
                height: 1.5,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _serviceRow() => Container(
    color: Colors.white,
    padding: const EdgeInsets.fromLTRB(20, 10, 20, 22),
    child: const Row(
      children: [
        _ServiceBadge(icon: Icons.verified_outlined, text: '正品保障'),
        SizedBox(width: 18),
        _ServiceBadge(icon: Icons.local_shipping_outlined, text: '极速发货'),
        SizedBox(width: 18),
        _ServiceBadge(icon: Icons.assignment_return_outlined, text: '售后无忧'),
      ],
    ),
  );

  Widget _options(ProductDetail? detail) {
    final firstSku = detail?.skus.firstOrNull;
    final spec = firstSku?.specText ?? '请选择规格';
    final delivery = detail?.delivery?.titles.firstOrNull ?? '快递配送';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      child: SurfaceCard(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            InkWell(
              onTap: () => _openPicker(buyNow: false),
              child: _optionRow('选择', spec, true),
            ),
            const Padding(padding: EdgeInsets.only(left: 18), child: Divider()),
            _optionRow('配送', delivery, false),
          ],
        ),
      ),
    );
  }

  Widget _optionRow(String title, String value, bool chevron) => SizedBox(
    height: 52,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          SizedBox(
            width: 40,
            child: Text(
              title,
              style: const TextStyle(color: AppColors.ink2, fontSize: 13),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppColors.ink, fontSize: 14),
            ),
          ),
          if (chevron)
            const Icon(
              Icons.chevron_right_rounded,
              color: Color(0xFFC8C8CE),
              size: 21,
            ),
        ],
      ),
    ),
  );

  Widget _detailSection(ProductDetail detail) => Container(
    color: Colors.white,
    margin: const EdgeInsets.only(top: 0),
    padding: const EdgeInsets.fromLTRB(18, 14, 18, 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '商品详情',
          style: TextStyle(
            color: AppColors.ink,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
        if (detail.detailText.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Text(
              detail.detailText,
              style: const TextStyle(
                color: AppColors.ink2,
                fontSize: 14,
                height: 1.7,
              ),
            ),
          ),
        ...detail.detailImages.map(
          (url) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: AppNetworkImage(
              url: url,
              fit: BoxFit.fitWidth,
              width: double.infinity,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _recommendationsBlock() => Padding(
    padding: const EdgeInsets.fromLTRB(0, 16, 0, 0),
    child: Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '同类推荐',
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 210,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _visibleRecommendations.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final item = _visibleRecommendations[index];
                return SizedBox(
                  width: 124,
                  child: GestureDetector(
                    onTap: () => Navigator.of(context).pushReplacement(
                      MaterialPageRoute(
                        builder: (_) => ProductDetailScreen(spu: item),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox.square(
                          dimension: 124,
                          child: AppNetworkImage(
                            url: item.image,
                            borderRadius: BorderRadius.circular(10),
                            onError: () => _markRecommendationFailed(item.id),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          item.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.ink,
                            fontSize: 12.5,
                          ),
                        ),
                        if (item.price != null)
                          Text(
                            '¥${money(item.price!)}',
                            style: const TextStyle(
                              color: AppColors.accent,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    ),
  );

  Widget _bottomBar({required bool soldOut}) => SafeArea(
    top: false,
    child: Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      child: Row(
        children: [
          _BottomIcon(
            icon: Icons.chat_bubble_outline_rounded,
            label: '客服',
            onTap: _openService,
          ),
          _BottomIcon(
            icon: _favorite
                ? Icons.favorite_rounded
                : Icons.favorite_border_rounded,
            label: '收藏',
            color: _favorite ? AppColors.accent : AppColors.ink2,
            onTap: _toggleFavorite,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SizedBox(
              height: 46,
              child: FilledButton(
                onPressed: soldOut ? null : () => _openPicker(buyNow: false),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.accent.withValues(alpha: 0.1),
                  foregroundColor: AppColors.accent,
                ),
                child: Text(soldOut ? '暂时缺货' : '加入购物车'),
              ),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: SizedBox(
              height: 46,
              child: FilledButton(
                onPressed: soldOut ? null : () => _openPicker(buyNow: true),
                child: Text(soldOut ? '暂时缺货' : '立即购买'),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  void _markRecommendationFailed(int id) {
    if (!mounted || !_failedRecommendationIds.add(id)) return;
    setState(() {});
  }
}

class _Gallery extends StatefulWidget {
  const _Gallery({required this.images, required this.onBack});
  final List<String> images;
  final VoidCallback onBack;
  @override
  State<_Gallery> createState() => _GalleryState();
}

class _GalleryState extends State<_Gallery> {
  int _index = 0;
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 390,
      child: Stack(
        children: [
          Positioned.fill(
            child: PageView.builder(
              itemCount: widget.images.isEmpty ? 1 : widget.images.length,
              onPageChanged: (index) => setState(() => _index = index),
              itemBuilder: (_, index) => AppNetworkImage(
                url: widget.images.isEmpty ? null : widget.images[index],
                fit: BoxFit.cover,
              ),
            ),
          ),
          Positioned(
            left: 14,
            top: MediaQuery.paddingOf(context).top + 8,
            child: Material(
              color: Colors.white.withValues(alpha: 0.86),
              shape: const CircleBorder(),
              child: IconButton(
                onPressed: widget.onBack,
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 19),
              ),
            ),
          ),
          if (widget.images.length > 1)
            Positioned(
              bottom: 14,
              left: 0,
              right: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  widget.images.length,
                  (index) => AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: index == _index ? 18 : 6,
                    height: 6,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color: index == _index
                          ? Colors.white
                          : Colors.white.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ServiceBadge extends StatelessWidget {
  const _ServiceBadge({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: AppColors.accent, size: 15),
        const SizedBox(width: 5),
        Text(text, style: const TextStyle(color: AppColors.ink2, fontSize: 12)),
      ],
    );
  }
}

class _BottomIcon extends StatelessWidget {
  const _BottomIcon({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color = AppColors.ink2,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color color;
  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        width: 46,
        height: 46,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 20, color: color),
            Text(label, style: TextStyle(color: color, fontSize: 9.5)),
          ],
        ),
      ),
    );
  }
}

extension<T> on List<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
