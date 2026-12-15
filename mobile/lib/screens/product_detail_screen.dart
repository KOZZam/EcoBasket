import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/product.dart';
import '../services/basket_store.dart';
import '../services/links.dart';
import '../widgets/green_score_badge.dart';

/// Product overview (Figma 5). Task 3.4 builds the MVP 3 design.
class ProductDetailScreen extends StatelessWidget {
  const ProductDetailScreen({super.key, required this.product});

  final Product product;

  Future<void> _addToBasket(BuildContext context) async {
    final store = context.read<BasketStore>();
    await store.add(product);
    if (!context.mounted) return;
    final count = store.quantityOf(product.barcode);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(count == 1
            ? 'Added to your basket.'
            : 'Added: $count in your basket.'),
      ));
  }

  @override
  Widget build(BuildContext context) {
    final score = product.greenScore;
    return Scaffold(
      appBar: AppBar(title: const Text('Product')),
      body: ListView(
        children: [
          Container(
            height: 250,
            color: Colors.grey[200],
            child: product.imageUrl == null
                ? const Icon(Icons.shopping_bag, size: 100, color: Colors.grey)
                : Image.network(
                    product.imageUrl!,
                    fit: BoxFit.contain,
                    semanticLabel: 'Photo of ${product.name}',
                    errorBuilder: (_, __, ___) => const Icon(
                        Icons.shopping_bag,
                        size: 100,
                        color: Colors.grey),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(product.name,
                    style: const TextStyle(
                        fontSize: 24, fontWeight: FontWeight.bold)),
                if (product.brand != null) ...[
                  const SizedBox(height: 4),
                  Text(product.brand!,
                      style: TextStyle(fontSize: 16, color: Colors.grey[700])),
                ],
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Row(
                      children: [
                        GreenScoreBadge(score, size: 64),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Green-Score',
                                  style: TextStyle(color: Colors.grey)),
                              Text(
                                score.isRated
                                    ? 'Environmental impact: ${score.label}'
                                    : 'Not rated',
                                style: const TextStyle(
                                    fontSize: 18, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'What is the Green-Score?',
                          icon: const Icon(Icons.help_outline),
                          onPressed: () =>
                              openLink(context, Links.greenScoreInfo),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (product.quantity != null)
                          _InfoRow('Quantity', product.quantity!),
                        if (product.nutriScore != null)
                          _InfoRow(
                              'Nutri-Score', product.nutriScore!.toUpperCase()),
                        if (product.ingredients != null)
                          _InfoRow('Ingredients', product.ingredients!),
                        _InfoRow('Barcode', product.barcode),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: () => _addToBasket(context),
                    icon: const Icon(Icons.shopping_basket),
                    label: const Text('Add to basket',
                        style: TextStyle(fontSize: 18)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF4CAF50),
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                OpenFoodFactsCredit(barcode: product.barcode),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Attribution required by the Open Food Facts licence (plan 1.6).
class OpenFoodFactsCredit extends StatelessWidget {
  const OpenFoodFactsCredit({super.key, required this.barcode});

  final String barcode;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: TextButton.icon(
        onPressed: () => openLink(context, Links.product(barcode)),
        icon: const Icon(Icons.open_in_new, size: 16),
        label: const Text('Data from Open Food Facts (ODbL)'),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(label,
                style: TextStyle(
                    color: Colors.grey[700], fontWeight: FontWeight.w500)),
          ),
          Expanded(
            child: Text(value,
                style: const TextStyle(fontWeight: FontWeight.w500)),
          ),
        ],
      ),
    );
  }
}
