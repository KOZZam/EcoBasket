import 'package:flutter/material.dart';

import '../models/product.dart';
import '../theme/app_theme.dart';
import 'green_score_badge.dart';
import 'product_image.dart';

/// A product row as in Figma 7 and 4.2: photo on the left, name in bold,
/// score badge, and an optional trailing control.
class ProductTile extends StatelessWidget {
  const ProductTile({
    super.key,
    required this.product,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.outlined = false,
    this.showScore = true,
    this.height = 96,
  });

  final Product product;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// Lime outline, as in the search results.
  final bool outlined;

  /// Search results have no score until the product is opened.
  final bool showScore;

  final double height;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(14);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: AppColors.card,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: outlined
              ? const BorderSide(color: AppColors.lime, width: 1.2)
              : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: height),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ClipRRect(
                    borderRadius: radius,
                    child: SizedBox(width: 96, child: ProductImage(product)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(product.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.strong),
                        if (subtitle != null)
                          Text(subtitle!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.small),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (showScore) GreenScoreBadge(product.greenScore, size: 34),
                  trailing ?? const SizedBox(width: 12),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
