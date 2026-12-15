import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/basket.dart';
import '../services/basket_store.dart';
import '../widgets/basket_summary_view.dart';
import '../widgets/green_score_badge.dart';
import 'product_detail_screen.dart';

/// Carts saved on the phone (Figma 9). Task 3.6 restyles it.
class MyCartsScreen extends StatelessWidget {
  const MyCartsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final carts = context.watch<BasketStore>().savedCarts;
    return Scaffold(
      appBar: AppBar(title: const Text('My carts')),
      body: carts.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'No saved carts yet. Save your basket after shopping to '
                  'see it here.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16),
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: carts.length,
              itemBuilder: (context, i) => _CartCard(carts[i]),
            ),
    );
  }
}

String cartTitle(SavedCart cart) {
  final date = DateFormat.yMMMd().format(cart.savedAt);
  return cart.shopName == null ? date : '$date at ${cart.shopName}';
}

class _CartCard extends StatelessWidget {
  const _CartCard(this.cart);

  final SavedCart cart;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => Navigator.push(context,
            MaterialPageRoute(builder: (_) => SavedCartScreen(cart: cart))),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(cartTitle(cart),
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              BasketSummaryView(cart.summary),
            ],
          ),
        ),
      ),
    );
  }
}

/// One saved cart (Figma 8). Task 3.6 adds the "Splendid!" design.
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
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _delete(context),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (cart.shopName != null)
            Text(cart.shopName!, style: const TextStyle(fontSize: 18)),
          const SizedBox(height: 8),
          BasketSummaryView(cart.summary),
          const SizedBox(height: 16),
          for (final item in cart.items)
            ListTile(
              leading: GreenScoreBadge(item.product.greenScore),
              title: Text(item.product.name),
              subtitle:
                  item.product.brand == null ? null : Text(item.product.brand!),
              trailing: Text('× ${item.quantity}'),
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
