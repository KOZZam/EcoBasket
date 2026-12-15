import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../services/basket_store.dart';
import '../widgets/empty_state.dart';
import '../widgets/product_tile.dart';
import 'product_detail_screen.dart';

/// Products scanned on this phone, newest first.
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final history = context.watch<BasketStore>().history;
    return Scaffold(
      appBar: AppBar(title: const Text('Scan history')),
      body: history.isEmpty
          ? const EmptyState(
              title: 'Nothing scanned yet',
              message: 'Products you scan appear here.',
            )
          : ListView.builder(
              padding: const EdgeInsets.all(20),
              itemCount: history.length,
              itemBuilder: (context, i) {
                final record = history[i];
                return ProductTile(
                  product: record.product,
                  subtitle: [
                    if (record.product.brand != null) record.product.brand!,
                    DateFormat.MMMd().add_Hm().format(record.scannedAt),
                  ].join(' · '),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) =>
                            ProductDetailScreen(product: record.product)),
                  ),
                );
              },
            ),
    );
  }
}
