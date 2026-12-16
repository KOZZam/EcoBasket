import 'package:flutter/material.dart';
import '../widgets/design_canvas.dart';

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
      body: Stack(
        children: [
          const Positioned.fill(child: _Decorations()),
          SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 48),
                      child: Column(
                        children: [
                          Text(heading(summary.goodShare),
                              style: AppText.title),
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
                // Fruit on a cloud, as placed in Figma 8.
                const DesignCanvas(
                  width: 393,
                  height: 266,
                  children: [
                    Positioned(
                        left: 20,
                        top: 103,
                        width: 352,
                        height: 151,
                        child: Art('deco_cloud_big')),
                    Positioned(
                        left: 64,
                        top: 0,
                        width: 321,
                        height: 263,
                        child: Art('celebration_fruit')),
                    Positioned(
                        left: 330,
                        top: 12,
                        width: 26,
                        height: 28,
                        child: Art('deco_heart_2')),
                  ],
                ),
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
        ],
      ),
    );
  }
}

/// Hearts, stars, sparkles, globes and a cloud around the text, placed as
/// in Figma 8 by their share of the screen.
class _Decorations extends StatelessWidget {
  const _Decorations();

  // (asset, centre x, centre y, width, height): positions as fractions of
  // the screen, sizes in points.
  static const _items = [
    ('deco_sparkle_gold', 0.265, 0.10, 12.0, 14.0),
    ('deco_heart_1', 0.18, 0.155, 27.0, 28.0),
    ('deco_globe_2', 0.81, 0.11, 50.0, 50.0),
    ('deco_star_orange', 0.2, 0.43, 45.0, 38.0),
    ('deco_sparkle_lime', 0.875, 0.398, 16.0, 17.0),
    ('deco_star_gold', 0.735, 0.494, 33.0, 36.0),
    ('deco_globe_1', 0.16, 0.528, 50.0, 50.0),
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth, h = box.maxHeight;
      return Stack(
        children: [
          for (final (name, x, y, width, height) in _items)
            Positioned(
              left: x * w - width / 2,
              top: y * h - height / 2,
              width: width,
              height: height,
              child: Art(name),
            ),
          // Runs off the right edge, as in the design.
          Positioned(
            right: 0,
            top: 0.4 * h,
            width: 115,
            height: 61,
            child: const Art('deco_cloud_small'),
          ),
        ],
      );
    });
  }
}
