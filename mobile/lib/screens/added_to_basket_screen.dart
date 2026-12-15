import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../models/product.dart';
import '../services/basket_store.dart';
import '../theme/app_theme.dart';
import '../widgets/basket_counter.dart';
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
            AspectRatio(
              aspectRatio: 306 / 269,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: SvgPicture.asset('assets/images/basket.svg',
                        excludeFromSemantics: true),
                  ),
                  FractionallySizedBox(
                    widthFactor: 0.62,
                    child: Container(
                      margin: const EdgeInsets.only(top: 50),
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                          color: AppColors.navy,
                          borderRadius: BorderRadius.circular(28)),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(product.name,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: AppText.section.copyWith(
                                  color: AppColors.lime, fontSize: 20)),
                          const SizedBox(height: 10),
                          GreenScoreBadge(score, size: 44),
                          const SizedBox(height: 8),
                          Text(
                            score.isRated
                                ? '${ScoreVerdictPill.text(score)}: '
                                    'Green-Score ${score.label}'
                                : 'This product is not rated',
                            textAlign: TextAlign.center,
                            style:
                                AppText.small.copyWith(color: AppColors.lime),
                          ),
                          if (count > 1)
                            Text('$count in your basket',
                                style: AppText.small
                                    .copyWith(color: AppColors.white)),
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
