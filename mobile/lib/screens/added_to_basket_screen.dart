import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/product.dart';
import '../services/basket_store.dart';
import '../theme/app_theme.dart';
import '../widgets/basket_counter.dart';
import '../widgets/design_canvas.dart';
import '../widgets/green_score_badge.dart';
import 'cart_screen.dart';
import 'scanner_screen.dart';

/// "Added to your basket" (Figma 6). Shows the product's score instead of
/// avoided g CO₂e (decision D5).
class AddedToBasketScreen extends StatelessWidget {
  const AddedToBasketScreen({super.key, required this.product});

  final Product product;

  /// Back to the camera if the person came from it, otherwise open it.
  void _scanMore(BuildContext context) {
    final navigator = Navigator.of(context);
    var foundScanner = false;
    navigator.popUntil((route) {
      if (route.settings.arguments == ScannerScreen.routeName) {
        foundScanner = true;
      }
      return foundScanner || route.isFirst;
    });
    if (!foundScanner) navigator.push(scannerRoute());
  }

  void _seeCart(BuildContext context) {
    final navigator = Navigator.of(context);
    navigator.popUntil((route) => route.isFirst);
    navigator.push(MaterialPageRoute(builder: (_) => const CartScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final count = context.watch<BasketStore>().quantityOf(product.barcode);
    final score = product.greenScore;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Close',
                  icon: const Icon(Icons.close,
                      color: AppColors.orange, size: 30),
                  onPressed: () => Navigator.pop(context),
                ),
                const Spacer(),
                const BasketCounter(),
              ],
            ),
            const Text('Added to your basket',
                style: AppText.section, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            // The grid basket of Figma 6; the product sits in its dark
            // middle (x 88–305, y 132–492 of the 393 × 611 drawing).
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 460),
              child: DesignCanvas(
                width: 393,
                height: 611,
                children: [
                  const Positioned.fill(child: Art('basket_grid')),
                  Positioned(
                    left: 96,
                    top: 140,
                    width: 201,
                    height: 344,
                    child: MediaQuery.withNoTextScaling(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(product.name,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: AppText.section.copyWith(
                                  color: AppColors.lime, fontSize: 26)),
                          const SizedBox(height: 18),
                          GreenScoreBadge(score, size: 64),
                          const SizedBox(height: 14),
                          Text(
                            score.isRated
                                ? '${ScoreVerdictPill.text(score)}: '
                                    'Green-Score ${score.label}'
                                : 'This product is not rated',
                            textAlign: TextAlign.center,
                            style: AppText.label
                                .copyWith(color: AppColors.lime, fontSize: 16),
                          ),
                          if (count > 1) ...[
                            const SizedBox(height: 8),
                            Text('$count in your basket',
                                style: AppText.label.copyWith(
                                    color: AppColors.white, fontSize: 15)),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: () => _seeCart(context),
                    child: const Text('SEE CART'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: () => _scanMore(context),
                    child: const Text('SCAN MORE'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
