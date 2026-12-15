import 'package:flutter/material.dart';

import '../models/product.dart';
import '../theme/app_theme.dart';

/// The product photo from Open Food Facts, or a plain grey box without one.
class ProductImage extends StatelessWidget {
  const ProductImage(this.product,
      {super.key, this.fit = BoxFit.cover, this.iconSize = 32});

  final Product product;
  final BoxFit fit;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      color: AppColors.placeholder,
      alignment: Alignment.center,
      child: Icon(Icons.shopping_bag_outlined,
          size: iconSize, color: AppColors.white),
    );
    final url = product.imageUrl;
    if (url == null) return placeholder;
    return Image.network(
      url,
      fit: fit,
      semanticLabel: 'Photo of ${product.name}',
      errorBuilder: (_, __, ___) => placeholder,
      loadingBuilder: (_, child, progress) =>
          progress == null ? child : Container(color: AppColors.card),
    );
  }
}
