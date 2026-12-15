import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/basket.dart';
import '../services/basket_store.dart';
import '../widgets/basket_summary_view.dart';
import '../widgets/green_score_badge.dart';
import 'product_detail_screen.dart';

/// The current basket, kept on the phone (plan 2.1). Task 3.6 restyles it.
class CartScreen extends StatelessWidget {
  const CartScreen({super.key});

  Future<void> _saveCart(BuildContext context, BasketStore store) async {
    final shopName = await showDialog<String>(
      context: context,
      builder: (_) => const _ShopNameDialog(),
    );
    if (shopName == null) return; // cancelled
    final cart = await store.saveCart(shopName: shopName);
    if (cart == null || !context.mounted) return;
    final share = cart.summary.goodSharePercent;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(share == null
          ? 'Cart saved.'
          : 'Cart saved: $share of it rated A or B.'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<BasketStore>();
    final items = store.basket;

    return Scaffold(
      appBar: AppBar(title: const Text('Basket')),
      body: items.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.shopping_basket_outlined,
                        size: 80, color: Colors.grey[400]),
                    const SizedBox(height: 16),
                    const Text('Your basket is empty',
                        style: TextStyle(fontSize: 18)),
                    const SizedBox(height: 8),
                    Text('Scan products to add them.',
                        style: TextStyle(color: Colors.grey[700])),
                  ],
                ),
              ),
            )
          : Column(
              children: [
                Expanded(
                  child: ListView.builder(
                    itemCount: items.length,
                    padding: const EdgeInsets.all(16),
                    itemBuilder: (context, index) =>
                        _BasketItemTile(items[index], store),
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surface,
                      boxShadow: const [
                        BoxShadow(
                            color: Color(0x1A000000),
                            blurRadius: 4,
                            offset: Offset(0, -2)),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        BasketSummaryView(store.basketSummary),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: ElevatedButton(
                            onPressed: () => _saveCart(context, store),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF4CAF50),
                              foregroundColor: Colors.white,
                            ),
                            child: const Text('Save cart',
                                style: TextStyle(fontSize: 18)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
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
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        contentPadding: const EdgeInsets.all(12),
        leading: GreenScoreBadge(product.greenScore),
        title: Text(product.name,
            style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: product.brand == null ? null : Text(product.brand!),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: item.quantity > 1 ? 'One less' : 'Remove',
              icon: Icon(item.quantity > 1
                  ? Icons.remove_circle_outline
                  : Icons.delete_outline),
              onPressed: () => store.setQuantity(product, item.quantity - 1),
            ),
            Text('${item.quantity}',
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            IconButton(
              tooltip: 'One more',
              icon: const Icon(Icons.add_circle_outline),
              onPressed: () => store.setQuantity(product, item.quantity + 1),
            ),
          ],
        ),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => ProductDetailScreen(product: product)),
        ),
      ),
    );
  }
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
      title: const Text('Save cart'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(
          labelText: 'Shop (optional)',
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
            child: const Text('Save')),
      ],
    );
  }
}
