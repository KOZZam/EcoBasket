import 'green_score.dart';
import 'packaging_part.dart';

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

  /// The parts of the packaging. Empty when Open Food Facts lists none, and
  /// for products saved before the app asked for them.
  final List<PackagingPart> packagingParts;

  /// Allergen tags such as "en:milk".
  final List<String> allergens;

  /// Where the ingredients come from, as typed on Open Food Facts.
  final String? origins;

  /// NOVA processing group, 1 (unprocessed) to 4 (ultra-processed).
  final int? novaGroup;

  /// Values per 100 g or 100 ml, keyed by [nutrientNames] keys.
  final Map<String, double> nutrition;

  /// Open Food Facts nutrient keys and how the app names them, in the order
  /// of a European nutrition label.
  static const nutrientNames = {
    'energy-kcal': 'Energy (kcal)',
    'fat': 'Fat',
    'saturated-fat': '  of which saturates',
    'carbohydrates': 'Carbohydrate',
    'sugars': '  of which sugars',
    'fiber': 'Fibre',
    'proteins': 'Protein',
    'salt': 'Salt',
  };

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
    this.packagingParts = const [],
    this.categories = const [],
    this.allergens = const [],
    this.origins,
    this.novaGroup,
    this.nutrition = const {},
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
        'packagings',
        'categories_tags',
        'allergens_tags',
        'origins',
        'nova_group',
        'nutriments',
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
      packagingParts: PackagingPart.listFrom(off['packagings']),
      categories: _tags(off['categories_tags']),
      allergens: _tags(off['allergens_tags']),
      origins: _text(off['origins']),
      novaGroup: _nova(off['nova_group']),
      nutrition: _nutrition(off['nutriments']),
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
        'packaging_parts': [for (final p in packagingParts) p.toJson()],
        'categories': categories,
        'allergens': allergens,
        'origins': origins,
        'nova_group': novaGroup,
        'nutrition': nutrition,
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
        packagingParts: PackagingPart.listFrom(json['packaging_parts']),
        categories: _tags(json['categories']),
        allergens: _tags(json['allergens']),
        origins: json['origins'] as String?,
        novaGroup: _nova(json['nova_group']),
        nutrition: {
          for (final MapEntry(:key, :value)
              in ((json['nutrition'] as Map?) ?? const {}).entries)
            if (value is num) key as String: value.toDouble(),
        },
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

  static int? _nova(Object? raw) {
    final group = _int(raw);
    return group != null && group >= 1 && group <= 4 ? group : null;
  }

  /// Reads the `<nutrient>_100g` values of [nutrientNames] from
  /// Open Food Facts' `nutriments` object.
  static Map<String, double> _nutrition(Object? raw) {
    if (raw is! Map) return const {};
    return {
      for (final key in nutrientNames.keys)
        if (raw['${key}_100g'] case final num value) key: value.toDouble(),
    };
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
