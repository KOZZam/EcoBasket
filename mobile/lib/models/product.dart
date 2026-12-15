import 'green_score.dart';

/// A food product, as read from Open Food Facts.
///
/// The barcode identifies a product; there is no server-side id.
class Product {
  final String barcode;
  final String name;
  final String? brand;
  final String? quantity;
  final String? imageUrl;
  final String? ingredients;
  final GreenScore greenScore;

  /// The 0–100 number behind [greenScore], when Open Food Facts has one.
  final int? greenScoreValue;

  /// Nutri-Score letter in lower case (a–e), or null when not available.
  final String? nutriScore;

  /// Open Food Facts tags such as "en:organic" or "en:plastic".
  final List<String> labels;
  final List<String> packaging;
  final List<String> categories;

  const Product({
    required this.barcode,
    required this.name,
    this.brand,
    this.quantity,
    this.imageUrl,
    this.ingredients,
    this.greenScore = GreenScore.unknown,
    this.greenScoreValue,
    this.nutriScore,
    this.labels = const [],
    this.packaging = const [],
    this.categories = const [],
  });

  /// Language order for names and ingredients, carried over from
  /// `get_product_name` in the old Flask code (app/services.py).
  static const nameLanguages = [
    'en',
    'de',
    'fr',
    'it',
    'es',
    'pt',
    'nl',
    'pl',
    'ru',
    'uk',
    'cs',
    'sk',
    'sv',
    'da',
    'fi',
    'no',
    'el',
    'tr',
    'ar',
    'he',
    'ja',
    'ko',
    'zh',
    'hi',
  ];

  /// The fields [fromOpenFoodFacts] reads. Request only these.
  static List<String> get openFoodFactsFields => [
        'code',
        for (final lc in nameLanguages) 'product_name_$lc',
        'product_name',
        'generic_name',
        for (final lc in nameLanguages) 'generic_name_$lc',
        'brands',
        'quantity',
        'image_front_url',
        'image_url',
        'ingredients_text',
        for (final lc in nameLanguages) 'ingredients_text_$lc',
        'environmental_score_grade',
        'environmental_score_score',
        'ecoscore_grade',
        'ecoscore_score',
        'nutriscore_grade',
        'labels_tags',
        'packaging_tags',
        'categories_tags',
      ];

  /// Builds a product from the `product` object of an Open Food Facts v3
  /// response. Missing or empty fields become null or empty lists.
  ///
  /// Returns null when the product has no usable name in any language.
  static Product? fromOpenFoodFacts(Map<String, dynamic> off,
      {required String barcode}) {
    final name = _pickName(off);
    if (name == null) return null;

    return Product(
      barcode: _text(off['code']) ?? barcode,
      name: name,
      brand: _text(off['brands']),
      quantity: _text(off['quantity']),
      imageUrl: _text(off['image_front_url']) ?? _text(off['image_url']),
      ingredients: _firstText(off, [
        for (final lc in nameLanguages) 'ingredients_text_$lc',
        'ingredients_text',
      ]),
      greenScore: _pickGreenScore(off),
      greenScoreValue:
          _int(off['environmental_score_score']) ?? _int(off['ecoscore_score']),
      nutriScore: _nutriScore(off['nutriscore_grade']),
      labels: _tags(off['labels_tags']),
      packaging: _tags(off['packaging_tags']),
      categories: _tags(off['categories_tags']),
    );
  }

  /// For saving on the phone. [fromJson] reads it back.
  Map<String, dynamic> toJson() => {
        'barcode': barcode,
        'name': name,
        'brand': brand,
        'quantity': quantity,
        'image_url': imageUrl,
        'ingredients': ingredients,
        'green_score': greenScore.code,
        'green_score_value': greenScoreValue,
        'nutri_score': nutriScore,
        'labels': labels,
        'packaging': packaging,
        'categories': categories,
      };

  factory Product.fromJson(Map<String, dynamic> json) => Product(
        barcode: json['barcode'] as String,
        name: json['name'] as String,
        brand: json['brand'] as String?,
        quantity: json['quantity'] as String?,
        imageUrl: json['image_url'] as String?,
        ingredients: json['ingredients'] as String?,
        greenScore: GreenScore.parse(json['green_score']),
        greenScoreValue: json['green_score_value'] as int?,
        nutriScore: json['nutri_score'] as String?,
        labels: _tags(json['labels']),
        packaging: _tags(json['packaging']),
        categories: _tags(json['categories']),
      );

  static String? _pickName(Map<String, dynamic> off) =>
      _firstText(off, [
        for (final lc in nameLanguages) 'product_name_$lc',
        'product_name',
        'generic_name',
        for (final lc in nameLanguages) 'generic_name_$lc',
      ]) ??
      // Any other language Open Food Facts happens to send.
      _firstText(off, [
        for (final key in off.keys)
          if (key.startsWith('product_name_')) key,
      ]);

  /// Prefers the newer `environmental_score_*` fields; Open Food Facts still
  /// fills only the older `ecoscore_*` ones for most products (checked
  /// 15 Dec 2026), so fall back to those.
  static GreenScore _pickGreenScore(Map<String, dynamic> off) {
    final newer = GreenScore.parse(off['environmental_score_grade']);
    if (newer != GreenScore.unknown) return newer;
    return GreenScore.parse(off['ecoscore_grade']);
  }

  static String? _nutriScore(Object? raw) {
    final grade = _text(raw)?.toLowerCase();
    return const {'a', 'b', 'c', 'd', 'e'}.contains(grade) ? grade : null;
  }

  static String? _firstText(Map<String, dynamic> off, List<String> keys) {
    for (final key in keys) {
      final value = _text(off[key]);
      if (value != null) return value;
    }
    return null;
  }

  static String? _text(Object? raw) {
    if (raw is! String) return null;
    final trimmed = raw.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static int? _int(Object? raw) => switch (raw) {
        int v => v,
        double v => v.round(),
        String v => int.tryParse(v),
        _ => null,
      };

  static List<String> _tags(Object? raw) =>
      raw is List ? raw.whereType<String>().toList() : const [];
}
