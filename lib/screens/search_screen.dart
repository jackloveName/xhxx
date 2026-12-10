import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/models.dart';
import '../services/mall_api.dart';
import '../widgets/common.dart';
import 'product_detail_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, required this.primaryCategoryId});
  final int primaryCategoryId;
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _api = MallApi();
  final _controller = TextEditingController();
  final _focus = FocusNode();
  Timer? _debounce;
  List<Spu> _results = const [];
  final Set<int> _failedImageIds = {};
  bool _loading = false;
  String? _error;

  List<Spu> get _visibleResults =>
      _results.where((item) => !_failedImageIds.contains(item.id)).toList();

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller
      ..removeListener(_onChanged)
      ..dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onChanged() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 320), _search);
    setState(() {});
  }

  Future<void> _search() async {
    final keyword = _controller.text.trim();
    if (keyword.isEmpty) {
      setState(() {
        _results = const [];
        _failedImageIds.clear();
        _loading = false;
        _error = null;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _failedImageIds.clear();
    });
    try {
      final data = await _api.search(
        page: 1,
        pageSize: 30,
        primaryCategoryId: widget.primaryCategoryId,
        keyword: keyword,
      );
      if (!mounted || keyword != _controller.text.trim()) return;
      final list = [...data.spus]..shuffle();
      list.sort((a, b) {
        if (a.available == b.available) return 0;
        return a.available ? -1 : 1;
      });
      setState(() {
        _results = list;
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

  @override
  Widget build(BuildContext context) {
    final hasQuery = _controller.text.trim().isNotEmpty;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 11),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF3F3F3),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.search_rounded,
                            color: AppColors.ink3,
                            size: 20,
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: TextField(
                              controller: _controller,
                              focusNode: _focus,
                              textInputAction: TextInputAction.search,
                              decoration: const InputDecoration(
                                hintText: '搜索商品、工艺',
                                isCollapsed: true,
                              ),
                              style: const TextStyle(fontSize: 14.5),
                            ),
                          ),
                          if (_controller.text.isNotEmpty)
                            IconButton(
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 32,
                                minHeight: 32,
                              ),
                              onPressed: _controller.clear,
                              icon: const Icon(
                                Icons.cancel_rounded,
                                color: AppColors.ink3,
                                size: 18,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text(
                      '取消',
                      style: TextStyle(color: AppColors.ink2, fontSize: 15),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(child: _content(hasQuery)),
          ],
        ),
      ),
    );
  }

  Widget _content(bool hasQuery) {
    if (!hasQuery) {
      return Padding(
        padding: const EdgeInsets.all(18),
        child: Align(
          alignment: Alignment.topLeft,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '试试这些',
                style: TextStyle(color: AppColors.ink3, fontSize: 13),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: ['耳机', '蓝牙', '礼盒', '家居', '文创']
                    .map(
                      (word) => ActionChip(
                        label: Text(word),
                        onPressed: () {
                          _controller.text = word;
                          _controller.selection = TextSelection.collapsed(
                            offset: word.length,
                          );
                        },
                      ),
                    )
                    .toList(),
              ),
            ],
          ),
        ),
      );
    }
    if (_loading && _results.isEmpty) {
      return const LoadingView(label: '正在搜索');
    }
    if (_error != null) {
      return EmptyState(
        icon: Icons.wifi_off_rounded,
        title: '搜索失败',
        message: _error!,
        actionText: '重试',
        onAction: _search,
      );
    }
    if (_visibleResults.isEmpty) {
      return EmptyState(
        icon: Icons.search_off_rounded,
        title: '没有找到「${_controller.text.trim()}」',
        message: '换个关键词试试，比如商品品类或工艺名称。',
      );
    }
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 18,
        crossAxisSpacing: 12,
        childAspectRatio: 0.64,
      ),
      itemCount: _visibleResults.length,
      itemBuilder: (context, index) {
        final spu = _visibleResults[index];
        return ProductCard(
          spu: spu,
          onImageFailure: () => _markImageFailed(spu.id),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => ProductDetailScreen(spu: spu)),
          ),
        );
      },
    );
  }

  void _markImageFailed(int id) {
    if (!mounted || !_failedImageIds.add(id)) return;
    setState(() {});
  }
}
