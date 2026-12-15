import 'product.dart';

/// Benefits and Concerns for the product page (plan 3.4), taken only from
/// facts Open Food Facts gives: labels, Nutri-Score and packaging. No
/// invented claims; a list is empty when there is nothing to say.
class ProductFacts {
  final List<String> benefits;
  final List<String> concerns;

  const ProductFacts(this.benefits, this.concerns);

  static const maxEach = 4;

  factory ProductFacts.of(Product product) {
    final benefits = <String>[];
    final concerns = <String>[];

    final nutri = product.nutriScore?.toUpperCase();
    if (nutri == 'A' || nutri == 'B') {
      benefits.add('Nutri-Score $nutri: good nutritional quality');
    } else if (nutri == 'D' || nutri == 'E') {
      concerns.add('Nutri-Score $nutri: lower nutritional quality');
    }

    // Only English tags read well; others such as "fr:triman" are skipped.
    for (final tag in product.labels) {
      if (benefits.length >= maxEach) break;
      if (!tag.startsWith('en:')) continue;
      final text = readableTag(tag);
      if (text.isNotEmpty && !benefits.contains(text)) benefits.add(text);
    }

    if (product.packaging.any((p) => p.contains('plastic'))) {
      concerns.add('Plastic in the packaging');
    }

    return ProductFacts(
        List.unmodifiable(benefits), List.unmodifiable(concerns.take(maxEach)));
  }

  /// "en:no-gluten" becomes "No gluten".
  static String readableTag(String tag) {
    final words =
        tag.substring(tag.indexOf(':') + 1).replaceAll('-', ' ').trim();
    if (words.isEmpty) return '';
    return words[0].toUpperCase() + words.substring(1);
  }
}
