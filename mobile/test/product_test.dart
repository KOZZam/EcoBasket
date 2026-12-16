import 'dart:convert';
import 'dart:io';

import 'package:ecobasket/models/green_score.dart';
import 'package:ecobasket/models/product.dart';
import 'package:flutter_test/flutter_test.dart';

/// The `product` object of a saved Open Food Facts v3 response.
Map<String, dynamic> fixture(String barcode) => jsonDecode(
        File('test/fixtures/off_$barcode.json').readAsStringSync())['product']
    as Map<String, dynamic>;

void main() {
  group('Product.fromOpenFoodFacts with real responses', () {
    test('Nutella: full response', () {
      final p = Product.fromOpenFoodFacts(fixture('3017620422003'),
          barcode: '3017620422003')!;
      expect(p.barcode, '3017620422003');
      expect(p.name, 'Nutella');
      expect(p.brand, 'Ferrero, Nutella');
      expect(p.greenScore, GreenScore.f);
      expect(p.greenScoreValue, 12);
      expect(p.nutriScore, 'e');
      expect(p.imageUrl, startsWith('https://images.openfoodfacts.org/'));
      expect(p.ingredients, startsWith('sugar, palm oil'));
      expect(p.labels, isNotEmpty);
      expect(p.packaging, isNotEmpty);
      expect(p.categories, contains('en:spreads'));
    });

    test('mineral water is not rated', () {
      final p = Product.fromOpenFoodFacts(fixture('9009700314135'),
          barcode: '9009700314135')!;
      expect(p.name, 'Mineralwasser');
      expect(p.brand, 'Vöslauer');
      expect(p.greenScore, GreenScore.notApplicable);
      expect(p.greenScore.label, 'Not rated');
      expect(p.greenScoreValue, isNull);
    });

    test('Schafkäse: German-only product', () {
      final p = Product.fromOpenFoodFacts(fixture('4099200020136'),
          barcode: '4099200020136')!;
      expect(p.name, 'Schafkäse');
      expect(p.brand, 'Hofer');
      expect(p.greenScore, GreenScore.e);
      expect(p.ingredients, contains('Schafmilch'));
    });
  });

  group('Product.fromOpenFoodFacts with missing fields', () {
    test('only a name: everything else empty, score unknown', () {
      final p =
          Product.fromOpenFoodFacts({'product_name': 'Bread'}, barcode: '123')!;
      expect(p.barcode, '123');
      expect(p.name, 'Bread');
      expect(p.brand, isNull);
      expect(p.quantity, isNull);
      expect(p.imageUrl, isNull);
      expect(p.ingredients, isNull);
      expect(p.greenScore, GreenScore.unknown);
      expect(p.greenScoreValue, isNull);
      expect(p.nutriScore, isNull);
      expect(p.labels, isEmpty);
      expect(p.packaging, isEmpty);
      expect(p.categories, isEmpty);
    });

    test('no name in any language: no product', () {
      expect(
        Product.fromOpenFoodFacts({'brands': 'X', 'product_name': '  '},
            barcode: '1'),
        isNull,
      );
    });

    test('blank strings and wrong types are treated as missing', () {
      final p = Product.fromOpenFoodFacts({
        'product_name': 'Milk',
        'brands': '',
        'labels_tags': 'not a list',
        'nutriscore_grade': 'unknown',
        'ecoscore_score': '40',
      }, barcode: '1')!;
      expect(p.brand, isNull);
      expect(p.labels, isEmpty);
      expect(p.nutriScore, isNull);
      expect(p.greenScoreValue, 40);
    });
  });

  group('name language order (from the old get_product_name)', () {
    test('English before German before the default name', () {
      final p = Product.fromOpenFoodFacts({
        'product_name': 'Default',
        'product_name_de': 'Deutsch',
        'product_name_en': 'English',
      }, barcode: '1')!;
      expect(p.name, 'English');
    });

    test('falls back to generic name, then any other language', () {
      expect(
        Product.fromOpenFoodFacts({'generic_name_de': 'Käse'}, barcode: '1')!
            .name,
        'Käse',
      );
      expect(
        Product.fromOpenFoodFacts({'product_name_hu': 'Sajt'}, barcode: '1')!
            .name,
        'Sajt',
      );
    });
  });

  test('newer environmental_score fields win when filled', () {
    final p = Product.fromOpenFoodFacts({
      'product_name': 'X',
      'environmental_score_grade': 'a-plus',
      'ecoscore_grade': 'b',
    }, barcode: '1')!;
    expect(p.greenScore, GreenScore.aPlus);
  });

  test('toJson and fromJson round-trip', () {
    final p = Product.fromOpenFoodFacts(fixture('3017620422003'),
        barcode: '3017620422003')!;
    final back = Product.fromJson(jsonDecode(jsonEncode(p.toJson())));
    expect(back.toJson(), p.toJson());
  });

  test('reads allergens, origin, NOVA group and nutrition per 100 g', () {
    final p = Product.fromOpenFoodFacts({
      'product_name': 'Spread',
      'allergens_tags': ['en:milk', 'en:nuts'],
      'origins': 'Italy',
      'nova_group': 4,
      'nutriments': {
        'energy-kcal_100g': 539,
        'fat_100g': 30.9,
        'salt_100g': '0.1', // Text values are ignored.
        'sugars': 56.3, // Per serving, not per 100 g: ignored.
      },
    }, barcode: '1')!;
    expect(p.allergens, ['en:milk', 'en:nuts']);
    expect(p.origins, 'Italy');
    expect(p.novaGroup, 4);
    expect(p.nutrition, {'energy-kcal': 539.0, 'fat': 30.9});

    final back = Product.fromJson(jsonDecode(jsonEncode(p.toJson())));
    expect(back.toJson(), p.toJson());
  });

  test('ignores a NOVA group outside 1 to 4', () {
    final p = Product.fromOpenFoodFacts(
        {'product_name': 'X', 'nova_group': 7}, barcode: '1')!;
    expect(p.novaGroup, isNull);
  });
}
