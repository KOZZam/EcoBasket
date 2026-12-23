import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../models/basket.dart';
import '../services/basket_store.dart';
import '../services/visit_counter.dart';
import '../theme/app_theme.dart';
import '../widgets/basket_summary_view.dart';
import '../widgets/empty_state.dart';
import '../widgets/product_tile.dart';
import 'celebration_screen.dart';
import 'product_detail_screen.dart';

/// The current basket (Figma 7), kept on the phone (plan 2.1).
class CartScreen extends StatelessWidget {
  const CartScreen({super.key});

  Future<void> _finish(BuildContext context, BasketStore store) async {
    final shopName = await showDialog<String>(
      context: context,
      builder: (_) => const _ShopNameDialog(),
    );
    if (shopName == null) return; // cancelled
    final SavedCart? saved;
    try {
      saved = await store.saveCart(shopName: shopName);
    } on StorageFull {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('The cart couldn\'t be saved: your browser\'s '
                'storage for EcoBasket is full. Your basket is kept. Delete '
                'some saved carts and try again.')));
      }
      return;
    }
    final cart = saved;
    if (cart == null) return;
    VisitCounter.count(VisitEvent.saveCart);
    if (!context.mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => CelebrationScreen(cart: cart)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<BasketStore>();
    final items = store.basket;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 8, 8),
              child: Row(
                children: [
                  SvgPicture.asset('assets/images/basket.svg',
                      height: 40,
                      colorFilter: const ColorFilter.mode(
                          AppColors.orange, BlendMode.srcIn),
                      excludeFromSemantics: true),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('Cart (${store.basketCount})',
                        style: AppText.section),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    icon: const Icon(Icons.close,
                        color: AppColors.orange, size: 30),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Expanded(
              child: items.isEmpty
                  ? const EmptyState(
                      title: 'Your basket is empty',
                      message: 'Scan products to add them.',
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                      children: [
                        for (final item in items) _BasketItemTile(item, store),
                      ],
                    ),
            ),
            if (items.isNotEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                decoration: const BoxDecoration(
                  color: AppColors.white,
                  border:
                      Border(top: BorderSide(color: AppColors.card, width: 2)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BasketSummaryView(store.basketSummary),
                    const SizedBox(height: 14),
                    Center(
                      child: FilledButton(
                        onPressed: () => _finish(context, store),
                        child: const Text('FINISH SHOPPING'),
                      ),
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

class _BasketItemTile extends StatelessWidget {
  const _BasketItemTile(this.item, this.store);

  final BasketItem item;
  final BasketStore store;

  @override
  Widget build(BuildContext context) {
    final product = item.product;
    return ProductTile(
      product: product,
      subtitle: product.brand,
      height: 124,
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => ProductDetailScreen(product: product)),
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _SmallIconButton(
            tooltip: 'One more',
            icon: Icons.add,
            onPressed: () => store.setQuantity(product, item.quantity + 1),
          ),
          Text('${item.quantity}', style: AppText.strong),
          _SmallIconButton(
            tooltip: item.quantity > 1 ? 'One less' : 'Remove',
            icon: item.quantity > 1 ? Icons.remove : Icons.delete_outline,
            color: item.quantity > 1 ? AppColors.navy : AppColors.orange,
            onPressed: () => store.setQuantity(product, item.quantity - 1),
          ),
        ],
      ),
    );
  }
}

class _SmallIconButton extends StatelessWidget {
  const _SmallIconButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.color = AppColors.navy,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;
  final Color color;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: tooltip,
        icon: Icon(icon, size: 20, color: color),
        style: IconButton.styleFrom(
            tapTargetSize: MaterialTapTargetSize.shrinkWrap),
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        onPressed: onPressed,
      );
}

/// Asks for an optional shop name. Returns null when cancelled.
class _ShopNameDialog extends StatefulWidget {
  const _ShopNameDialog();

  @override
  State<_ShopNameDialog> createState() => _ShopNameDialogState();
}

class _ShopNameDialogState extends State<_ShopNameDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Finish shopping'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(
          labelText: 'Where did you shop? (optional)',
          hintText: 'For example Billa am Naschmarkt',
        ),
        onSubmitted: (value) => Navigator.pop(context, value),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel')),
        TextButton(
            onPressed: () => Navigator.pop(context, _controller.text),
            child: const Text('Save cart')),
      ],
    );
  }
}
