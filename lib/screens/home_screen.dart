import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_config.dart';
import '../core/app_theme.dart';
import '../models/models.dart';
import '../services/borrow_contact_flow.dart';
import '../services/mall_api.dart';
import '../stores/borrow_store.dart';
import '../stores/session_store.dart';
import '../widgets/borrow_card.dart';
import '../widgets/common.dart';
import '../widgets/contact_permission_dialog.dart';
import 'borrow_agreement_screen.dart';
import 'product_detail_screen.dart';
import 'search_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _api = MallApi();
  final _scroll = ScrollController();
  late final PageController _heroController;
  Timer? _heroTimer;
  List<Category> _categories = const [];
  List<Spu> _products = const [];
  final Set<int> _failedImageIds = {};
  int? _selectedCategoryId;
  int _page = 1;
  int _pages = 1;
  int _total = 0;
  bool _loading = true;
  bool _loadingMore = false;
  bool _showBackToTop = false;
  String? _error;
  String? _loadMoreError;
  bool _openingBorrowService = false;
  BorrowContactFlow? _borrowContactFlow;

  List<Spu> get _visibleProducts =>
      _products.where((item) => !_failedImageIds.contains(item.id)).toList();

  int get _visibleProductTotal =>
      max(_total - _failedImageIds.length, _visibleProducts.length);

  @override
  void initState() {
    super.initState();
    _heroController = PageController();
    _scroll.addListener(_onScroll);
    _heroTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      final items = _visibleProducts.take(10).toList();
      if (!mounted || items.length < 2 || !_heroController.hasClients) {
        return;
      }
      final currentPage = _heroController.page?.round() ?? 0;
      _heroController.animateToPage(
        currentPage + 1,
        duration: const Duration(milliseconds: 520),
        curve: Curves.easeInOutCubic,
      );
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void dispose() {
    _borrowContactFlow?.cancel();
    _heroTimer?.cancel();
    _heroController.dispose();
    _scroll
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final session = context.watch<SessionStore>();
    unawaited(_loadBorrowServiceUri(session));
  }

  void _onScroll() {
    final show = _scroll.hasClients && _scroll.offset > 600;
    if (show != _showBackToTop) setState(() => _showBackToTop = show);
    if (_scroll.hasClients &&
        _scroll.position.extentAfter < 400 &&
        !_loading &&
        !_loadingMore &&
        _page < _pages) {
      _loadPage(_page + 1);
    }
  }

  Future<void> _start() async {
    if (_categories.isNotEmpty) {
      await _refreshAll();
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final categories = await _api.categories();
      if (!mounted) return;
      setState(() {
        _categories = categories;
        _selectedCategoryId = categories.firstOrNull?.id;
      });
      if (_selectedCategoryId != null) {
        await _loadPage(1, reset: true);
      } else {
        setState(() => _loading = false);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  Future<void> _refreshAll() async {
    final session = context.read<SessionStore>();
    final borrow = context.read<BorrowStore>();
    await session.refreshProfile();
    if (!mounted) return;
    await Future.wait([
      borrow.refresh(session.profile),
      if (session.borrowEnabled) _loadBorrowServiceUri(session, force: true),
      if (_selectedCategoryId != null) _loadPage(1, reset: true),
    ]);
  }

  Future<void> _loadBorrowServiceUri(
    SessionStore session, {
    bool force = false,
  }) async {
    await context.read<BorrowStore>().refreshServiceUri(
      session.profile,
      force: force,
    );
  }

  Future<void> _openBorrowService() async {
    if (_openingBorrowService) return;
    final session = context.read<SessionStore>();
    if (!session.borrowEnabled) return;
    final borrow = context.read<BorrowStore>();
    setState(() => _openingBorrowService = true);
    try {
      await borrow.ensureServiceData(session.profile);
      if (!mounted) return;
      final uri = borrow.serviceUri;
      if (uri == null || !borrow.hasServiceData) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('服务入口暂不可用，请稍后再试')));
        return;
      }
      final enableUniBridge = borrow.redirectMethod != 'shop';
      final showAppBar = borrow.redirectMethod != 'shop';
      if (!enableUniBridge) {
        final flow = BorrowContactFlow(
          session: session,
          borrow: borrow,
          showPermissionReminder: () =>
              ContactPermissionDialog.showAndOpenSettings(context),
        );
        _borrowContactFlow = flow;
        try {
          final result = await flow.ensureShopRequirement();
          if (!mounted || result == BorrowContactFlowResult.cancelled) return;
        } finally {
          if (identical(_borrowContactFlow, flow)) _borrowContactFlow = null;
        }
      }
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => BorrowAgreementScreen(
            serviceUri: uri,
            enableUniBridge: enableUniBridge,
            showAppBar: showAppBar,
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('$error')));
    } finally {
      if (mounted) setState(() => _openingBorrowService = false);
    }
  }

  Future<void> _selectCategory(int id) async {
    if (id == _selectedCategoryId) return;
    setState(() {
      _selectedCategoryId = id;
      _failedImageIds.clear();
    });
    if (_heroController.hasClients) {
      _heroController.jumpToPage(0);
    }
    await _loadPage(1, reset: true);
  }

  Future<void> _loadPage(int page, {bool reset = false}) async {
    final categoryId = _selectedCategoryId;
    if (categoryId == null) return;
    if (page > 1 && (_loadingMore || _loading)) return;
    setState(() {
      if (page == 1) {
        _loading = true;
        _error = null;
        _loadMoreError = null;
        _failedImageIds.clear();
      } else {
        _loadingMore = true;
      }
    });
    try {
      final data = await _api.search(
        page: page,
        pageSize: 10,
        primaryCategoryId: categoryId,
      );
      final fresh = [...data.spus]..shuffle(Random());
      fresh.sort((a, b) {
        if (a.available == b.available) return 0;
        return a.available ? -1 : 1;
      });
      if (!mounted) return;
      setState(() {
        _products = reset ? fresh : [..._products, ...fresh];
        _page = page;
        _pages = max(data.pages, 1);
        _total = max(data.total, _products.length);
        _loading = false;
        _loadingMore = false;
        _loadMoreError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        if (reset) {
          _error = error.toString();
        } else {
          _loadMoreError = error.toString();
        }
        _loading = false;
        _loadingMore = false;
      });
    }
  }

  void _openProduct(Spu spu) {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => ProductDetailScreen(spu: spu)));
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionStore>();
    final borrow = context.watch<BorrowStore>();
    final showBorrow =
        session.borrowEnabled &&
        borrow.state != BorrowVerificationState.unavailable;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            RefreshIndicator(
              color: AppColors.accent,
              onRefresh: _refreshAll,
              child: CustomScrollView(
                controller: _scroll,
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(child: _header()),
                  SliverToBoxAdapter(
                    child: showBorrow
                        ? BorrowFeatureCard(
                            store: borrow,
                            busy: _openingBorrowService,
                            onApply: _openBorrowService,
                          )
                        : _hero(),
                  ),
                  SliverToBoxAdapter(child: _categoryBar()),
                  SliverToBoxAdapter(child: _sectionHeader()),
                  if (_loading && _visibleProducts.isEmpty)
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                      sliver: SliverGrid.builder(
                        itemCount: 6,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              mainAxisSpacing: 18,
                              crossAxisSpacing: 12,
                              childAspectRatio: 0.66,
                            ),
                        itemBuilder: (_, _) => const _SkeletonProduct(),
                      ),
                    )
                  else if (_error != null && _visibleProducts.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: EmptyState(
                        icon: Icons.wifi_off_rounded,
                        title: '没有加载出来',
                        message: _error!,
                        actionText: '重试',
                        onAction: _start,
                      ),
                    )
                  else if (_visibleProducts.isEmpty)
                    const SliverFillRemaining(
                      hasScrollBody: false,
                      child: EmptyState(
                        icon: Icons.inventory_2_outlined,
                        title: '这个分类还没有商品',
                        message: '换一个分类看看。',
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                      sliver: SliverGrid.builder(
                        itemCount: _visibleProducts.length,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              mainAxisSpacing: 18,
                              crossAxisSpacing: 12,
                              childAspectRatio: 0.64,
                            ),
                        itemBuilder: (context, index) {
                          final spu = _visibleProducts[index];
                          return ProductCard(
                            spu: spu,
                            onTap: () => _openProduct(spu),
                            onImageFailure: () => _markImageFailed(spu.id),
                          );
                        },
                      ),
                    ),
                  SliverToBoxAdapter(child: _footer()),
                  const SliverToBoxAdapter(child: SizedBox(height: 24)),
                ],
              ),
            ),
            if (_showBackToTop)
              Positioned(
                right: 18,
                bottom: 20,
                child: FloatingActionButton.small(
                  heroTag: null,
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.ink,
                  elevation: 4,
                  onPressed: () => _scroll.animateTo(
                    0,
                    duration: const Duration(milliseconds: 350),
                    curve: Curves.easeOutCubic,
                  ),
                  child: const Icon(Icons.arrow_upward_rounded),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _header() => Padding(
    padding: const EdgeInsets.fromLTRB(20, 6, 16, 12),
    child: Row(
      children: [
        const BrandMark(),
        const SizedBox(width: 9),
        const Text(
          AppConfig.brandName,
          style: TextStyle(
            color: AppColors.ink,
            fontSize: 16,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.4,
          ),
        ),
        const Spacer(),
        Material(
          color: Colors.white,
          shape: const CircleBorder(side: BorderSide(color: AppColors.line)),
          child: IconButton(
            tooltip: '搜索商品',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) =>
                    SearchScreen(primaryCategoryId: _selectedCategoryId ?? 0),
              ),
            ),
            icon: const Icon(Icons.search_rounded, size: 22),
          ),
        ),
      ],
    ),
  );

  Widget _hero() {
    final items = _visibleProducts.take(10).toList();
    if (items.isEmpty) {
      return Container(
        height: 200,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        padding: const EdgeInsets.all(18),
        alignment: Alignment.bottomLeft,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: const LinearGradient(
            colors: [Color(0xFFDDBD9E), Color(0xFF8C6B51)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '线上臻选 · 线下悦享',
              style: TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(height: 6),
            Text('精选商品', style: TextStyle(color: Colors.white)),
          ],
        ),
      );
    }
    return SizedBox(
      height: 212,
      child: PageView.builder(
        padEnds: false,
        controller: _heroController,
        itemBuilder: (context, index) {
          final product = items[index % items.length];
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: GestureDetector(
              onTap: () => _openProduct(product),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AppNetworkImage(
                      url: product.image,
                      onError: () => _markImageFailed(product.id),
                    ),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Colors.transparent, Color(0xBD000000)],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                        ),
                      ),
                    ),
                    Positioned(
                      left: 18,
                      right: 18,
                      bottom: 18,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (product.sellingPoint?.isNotEmpty == true)
                            Text(
                              product.sellingPoint!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xD9FFFFFF),
                                fontSize: 12,
                              ),
                            ),
                          const SizedBox(height: 6),
                          Text(
                            product.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              shadows: [
                                Shadow(color: Colors.black38, blurRadius: 6),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.22),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: const Text(
                                  '查看商品',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                              const Spacer(),
                              Text(
                                '${(index % items.length) + 1} / ${items.length}',
                                style: const TextStyle(
                                  color: Color(0xCCFFFFFF),
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _categoryBar() => SizedBox(
    height: 70,
    child: ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      scrollDirection: Axis.horizontal,
      itemCount: _categories.length,
      separatorBuilder: (_, _) => const SizedBox(width: 8),
      itemBuilder: (context, index) {
        final category = _categories[index];
        final selected = category.id == _selectedCategoryId;
        return Material(
          color: selected ? AppColors.accent : Colors.white,
          shape: StadiumBorder(
            side: BorderSide(
              color: selected ? Colors.transparent : AppColors.line,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(30),
            onTap: () => _selectCategory(category.id),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Center(
                child: Text(
                  category.name,
                  style: TextStyle(
                    color: selected ? Colors.white : AppColors.ink2,
                    fontSize: 13.5,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );

  Widget _sectionHeader() => Padding(
    padding: const EdgeInsets.fromLTRB(18, 4, 18, 12),
    child: Row(
      children: [
        const Text(
          '臻选臻品',
          style: TextStyle(
            color: AppColors.ink,
            fontSize: 17,
            fontWeight: FontWeight.w600,
          ),
        ),
        const Spacer(),
        if (_visibleProductTotal > 0)
          Text(
            '共 $_visibleProductTotal 件',
            style: const TextStyle(color: AppColors.ink3, fontSize: 12),
          ),
      ],
    ),
  );

  Widget _footer() {
    if (_loadMoreError != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 22),
        child: Column(
          children: [
            const Text(
              '加载更多失败',
              style: TextStyle(color: AppColors.ink2, fontSize: 12.5),
            ),
            TextButton(
              onPressed: () => _loadPage(_page + 1),
              child: const Text('重试'),
            ),
          ],
        ),
      );
    }
    if (_loadingMore) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 22),
        child: Center(
          child: SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    if (_visibleProducts.isNotEmpty && _page >= _pages) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 22),
        child: Center(
          child: Text(
            '已经到底了',
            style: TextStyle(color: AppColors.ink3, fontSize: 12),
          ),
        ),
      );
    }
    return const SizedBox(height: 20);
  }

  void _markImageFailed(int id) {
    if (!mounted || !_failedImageIds.add(id)) return;
    setState(() {});
  }
}

class _SkeletonProduct extends StatelessWidget {
  const _SkeletonProduct();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFFF0F0F0),
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        const SizedBox(height: 9),
        Container(height: 12, color: const Color(0xFFF0F0F0)),
        const SizedBox(height: 7),
        Container(height: 10, width: 90, color: const Color(0xFFF3F3F3)),
      ],
    );
  }
}

extension<T> on List<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
