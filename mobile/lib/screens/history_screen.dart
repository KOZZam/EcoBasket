import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../services/basket_store.dart';
import '../widgets/green_score_badge.dart';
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
          ? const Center(
              child: Text('Products you scan appear here.',
                  style: TextStyle(fontSize: 16)),
            )
          : ListView.builder(
              itemCount: history.length,
              itemBuilder: (context, i) {
                final record = history[i];
                return ListTile(
                  leading: GreenScoreBadge(record.product.greenScore),
                  title: Text(record.product.name),
                  subtitle: Text([
                    if (record.product.brand != null) record.product.brand!,
                    DateFormat.yMMMd().add_Hm().format(record.scannedAt),
                  ].join(' · ')),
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
