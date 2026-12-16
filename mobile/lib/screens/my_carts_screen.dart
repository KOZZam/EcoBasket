import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/basket.dart';
import '../services/basket_store.dart';
import '../theme/app_theme.dart';
import '../widgets/basket_counter.dart';
import '../widgets/basket_summary_view.dart';
import '../widgets/empty_state.dart';
import '../widgets/product_image.dart';
import '../widgets/product_tile.dart';
import 'product_detail_screen.dart';

/// Carts saved on the phone (Figma 9).
class MyCartsScreen extends StatelessWidget {
  const MyCartsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final carts = context.watch<BasketStore>().savedCarts;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 8, 20, 8),
              child: Row(
                children: [
                  Expanded(child: Text('My carts', style: AppText.title)),
                  BasketCounter(),
                ],
              ),
            ),
            Expanded(
              child: carts.isEmpty
                  ? const EmptyState(
                      title: 'No saved carts yet',
                      message: 'Open your basket and tap Finish shopping '
                          'after you shop. Your carts appear here.',
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
                      itemCount: carts.length,
                      itemBuilder: (context, i) => _CartRow(carts[i]),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

String cartTitle(SavedCart cart) {
  final date = DateFormat.yMMMd().format(cart.savedAt);
  return cart.shopName == null ? date : '$date at ${cart.shopName}';
}

class _CartRow extends StatelessWidget {
  const _CartRow(this.cart);

  final SavedCart cart;

  @override
  Widget build(BuildContext context) {
    final summary = cart.summary;
    final count = cart.items.fold(0, (sum, i) => sum + i.quantity);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.push(context,
            MaterialPageRoute(builder: (_) => SavedCartScreen(cart: cart))),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: 96,
                height: 96,
                child: cart.items.isEmpty
                    ? Container(color: AppColors.placeholder)
                    : ProductImage(cart.items.first.product),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(cart.shopName ?? 'Cart',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.label),
                  const SizedBox(height: 6),
                  Text(DateFormat.MMMMd().format(cart.savedAt),
                      style: AppText.label),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(count == 1 ? '1 product' : '$count products',
                      textAlign: TextAlign.end, style: AppText.label),
                  const SizedBox(height: 6),
                  Text(
                    summary.goodSharePercent == null
                        ? 'not rated'
                        : '${summary.goodSharePercent} A or B',
                    style: AppText.strong,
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

/// One saved cart.
class SavedCartScreen extends StatelessWidget {
  const SavedCartScreen({super.key, required this.cart});

  final SavedCart cart;

  Future<void> _delete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this cart?'),
        content: const Text('It will be removed from this phone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              style: TextButton.styleFrom(foregroundColor: AppColors.orange),
              child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await context.read<BasketStore>().deleteSavedCart(cart.id);
    if (context.mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(DateFormat.yMMMd().format(cart.savedAt)),
        actions: [
          IconButton(
            tooltip: 'Delete cart',
            icon: const Icon(Icons.delete_outline, color: AppColors.orange),
            onPressed: () => _delete(context),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (cart.shopName != null) ...[
            Row(
              children: [
                const Icon(Icons.place_outlined, color: AppColors.navy),
                const SizedBox(width: 4),
                Text('at ${cart.shopName}', style: AppText.label),
              ],
            ),
            const SizedBox(height: 12),
          ],
          BasketSummaryView(cart.summary),
          const SizedBox(height: 20),
          for (final item in cart.items)
            ProductTile(
              product: item.product,
              subtitle: '× ${item.quantity}',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => ProductDetailScreen(product: item.product)),
              ),
            ),
        ],
      ),
    );
  }
}
