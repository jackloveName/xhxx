import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../core/json_utils.dart';
import '../models/models.dart';
import '../stores/cart_store.dart';
import '../stores/session_store.dart';
import '../widgets/common.dart';
import 'checkout_screen.dart';
import 'login_screen.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({super.key, required this.goHome});
  final VoidCallback goHome;

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final session = context.read<SessionStore>();
      if (session.isLoggedIn) context.read<CartStore>().load();
    });
  }

  Future<void> _login() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const LoginScreen()));
    if (mounted && context.read<SessionStore>().isLoggedIn) {
      await context.read<CartStore>().load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionStore>();
    final cart = context.watch<CartStore>();
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Container(
              height: 52,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              color: Colors.white,
              child: Row(
                children: [
                  const Text(
                    '购物车',
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  if (session.isLoggedIn && cart.products.isNotEmpty)
                    Text(
                      '${cart.products.length} 种商品',
                      style: const TextStyle(
                        color: AppColors.ink3,
                        fontSize: 12,
                      ),
                    ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(child: _content(session, cart)),
          ],
        ),
      ),
    );
  }

  Widget _content(SessionStore session, CartStore cart) {
    if (!session.isLoggedIn) {
      return EmptyState(
        icon: Icons.shopping_cart_outlined,
        title: '登录后查看购物车',
        message: '购物车保存在账号下，换设备也能同步。',
        actionText: '去登录',
        onAction: _login,
      );
    }
    if (cart.loading && cart.products.isEmpty) {
      return const LoadingView();
    }
    if (cart.error != null && cart.products.isEmpty) {
      return EmptyState(
        icon: Icons.wifi_off_rounded,
        title: '购物车加载失败',
        message: cart.error!,
        actionText: '重试',
        onAction: cart.load,
      );
    }
    if (cart.products.isEmpty) {
      return EmptyState(
        icon: Icons.shopping_cart_outlined,
        title: '购物车还是空的',
        message: '去首页挑几件喜欢的商品吧。',
        actionText: '去逛逛',
        onAction: widget.goHome,
      );
    }
    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            color: AppColors.accent,
            onRefresh: cart.load,
            child: ListView.separated(
              padding: const EdgeInsets.all(14),
              itemCount: cart.products.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) =>
                  _CartRow(product: cart.products[index]),
            ),
          ),
        ),
        _checkoutBar(cart),
      ],
    );
  }

  Widget _checkoutBar(CartStore cart) => SafeArea(
    top: false,
    child: Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      child: Row(
        children: [
          InkWell(
            onTap: () async {
              final error = await cart.toggleAll();
              if (error != null && mounted) {
                showAppMessage(context, error);
              }
            },
            child: Row(
              children: [
                Icon(
                  cart.allChecked
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: cart.allChecked ? AppColors.accent : AppColors.ink3,
                ),
                const SizedBox(width: 6),
                const Text(
                  '全选',
                  style: TextStyle(color: AppColors.ink2, fontSize: 13),
                ),
              ],
            ),
          ),
          const Spacer(),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const Text(
                '合计',
                style: TextStyle(color: AppColors.ink3, fontSize: 11),
              ),
              Text(
                '¥${money(cart.selectedTotal)}',
                style: const TextStyle(
                  color: AppColors.accent,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(width: 14),
          SizedBox(
            height: 44,
            child: FilledButton(
              onPressed: cart.selectedProducts.isEmpty
                  ? null
                  : () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const CheckoutScreen()),
                    ),
              child: Text('去结算(${cart.selectedCount})'),
            ),
          ),
        ],
      ),
    ),
  );
}

class _CartRow extends StatelessWidget {
  const _CartRow({required this.product});
  final CartProduct product;

  @override
  Widget build(BuildContext context) {
    final cart = context.read<CartStore>();
    return Opacity(
      opacity: product.disabled ? 0.55 : 1,
      child: SurfaceCard(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 22),
              child: InkWell(
                onTap: () async {
                  final error = await cart.toggle(product);
                  if (error != null && context.mounted) {
                    showAppMessage(context, error);
                  }
                },
                child: Icon(
                  product.checked
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: product.checked ? AppColors.accent : AppColors.ink3,
                ),
              ),
            ),
            const SizedBox(width: 11),
            SizedBox.square(
              dimension: 68,
              child: AppNetworkImage(
                url: product.image,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          product.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.ink,
                            fontSize: 14,
                            height: 1.35,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 32,
                          minHeight: 32,
                        ),
                        onPressed: () async {
                          final error = await cart.remove(product);
                          if (error != null && context.mounted) {
                            showAppMessage(context, error);
                          }
                        },
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 18,
                          color: AppColors.ink3,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    product.skuName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.ink3,
                      fontSize: 11.5,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      Text(
                        '¥${money(product.price)}',
                        style: const TextStyle(
                          color: AppColors.accent,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      _QuantityStepper(product: product),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuantityStepper extends StatelessWidget {
  const _QuantityStepper({required this.product});
  final CartProduct product;

  @override
  Widget build(BuildContext context) {
    final cart = context.read<CartStore>();
    return Container(
      height: 38,
      decoration: BoxDecoration(
        color: const Color(0xFFF4F4F4),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        children: [
          _Step(
            icon: Icons.remove_rounded,
            onTap: () async {
              final error = await cart.changeCount(product, -1);
              if (error != null && context.mounted) {
                showAppMessage(context, error);
              }
            },
          ),
          SizedBox(
            width: 32,
            child: Text(
              '${product.quantity}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
            ),
          ),
          _Step(
            icon: Icons.add_rounded,
            onTap: () async {
              final error = await cart.changeCount(product, 1);
              if (error != null && context.mounted) {
                showAppMessage(context, error);
              }
            },
          ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        width: 34,
        height: 38,
        child: Icon(icon, size: 16, color: AppColors.ink),
      ),
    );
  }
}
