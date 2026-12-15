import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../screens/cart_screen.dart';
import '../services/basket_store.dart';
import '../theme/app_theme.dart';

/// The orange basket counter at the top right of the MVP 3 screens.
/// Tapping it opens the basket.
class BasketCounter extends StatelessWidget {
  const BasketCounter({super.key});

  @override
  Widget build(BuildContext context) {
    final count = context.watch<BasketStore>().basketCount;
    return Tooltip(
      message: 'Basket, $count ${count == 1 ? 'product' : 'products'}',
      excludeFromSemantics: false,
      child: Semantics(
        button: true,
        child: GestureDetector(
          onTap: () => openBasket(context),
          child: Container(
            width: 38,
            height: 52,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AppColors.white,
              border: Border.all(color: AppColors.orange, width: 2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.orange,
                borderRadius: BorderRadius.circular(8),
              ),
              child: FittedBox(
                child: Text('$count',
                    style: const TextStyle(
                        fontFamily: AppText.heading,
                        fontSize: 18,
                        color: AppColors.white)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

void openBasket(BuildContext context) => Navigator.push(
    context, MaterialPageRoute(builder: (_) => const CartScreen()));
