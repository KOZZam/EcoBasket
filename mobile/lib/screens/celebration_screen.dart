import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../models/basket.dart';
import '../theme/app_theme.dart';

/// "Splendid!" after finishing shopping (Figma 8). Shows the share of good
/// choices in the basket instead of avoided g CO₂e (decision D5).
class CelebrationScreen extends StatelessWidget {
  const CelebrationScreen({super.key, required this.cart});

  final SavedCart cart;

  /// Only cheer when there is something to cheer about.
  static String heading(double? goodShare) => switch (goodShare) {
        null => 'Basket saved',
        >= 0.5 => 'Splendid!',
        > 0 => 'Good start!',
        _ => 'Basket saved',
      };

  @override
  Widget build(BuildContext context) {
    final summary = cart.summary;
    final share = summary.goodSharePercent;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 48),
                  child: Column(
                    children: [
                      Text(heading(summary.goodShare), style: AppText.title),
                      const SizedBox(height: 16),
                      if (share == null)
                        const Text(
                          'Your basket is saved. None of its products has a '
                          'Green-Score yet, so there is no share to show.',
                          style: AppText.label,
                          textAlign: TextAlign.center,
                        )
                      else ...[
                        Text(share,
                            style: AppText.title.copyWith(fontSize: 44)),
                        const SizedBox(height: 12),
                        const Text(
                          'of the rated products in today\'s basket were '
                          'good choices, with a Green-Score of A or B.',
                          style: AppText.label,
                          textAlign: TextAlign.center,
                        ),
                        if (summary.goodChoices == 0) ...[
                          const SizedBox(height: 12),
                          const Text(
                            'Next time, try Search to find products rated '
                            'A or B.',
                            style: AppText.label,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
            ),
            SvgPicture.asset('assets/images/celebration_fruit.svg',
                width: 340, excludeFromSemantics: true),
            const SizedBox(height: 12),
            Material(
              color: AppColors.navyTint,
              borderRadius: BorderRadius.circular(16),
              child: IconButton(
                tooltip: 'Home',
                iconSize: 36,
                padding: const EdgeInsets.all(14),
                icon: const Icon(Icons.home_rounded, color: AppColors.navy),
                onPressed: () =>
                    Navigator.popUntil(context, (route) => route.isFirst),
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}
