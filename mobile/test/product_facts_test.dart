import 'package:ecobasket/models/product.dart';
import 'package:ecobasket/models/product_facts.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Nutella: labels are benefits, Nutri-Score E and plastic are concerns',
      () {
    const nutella = Product(
      barcode: '3017620422003',
      name: 'Nutella',
      nutriScore: 'e',
      labels: ['en:vegetarian', 'en:no-gluten', 'fr:triman'],
      packaging: [
        'en:jar: clear glass (recycle)',
        'en:lid: plastic (recycle in sorting bin)',
      ],
    );
    final facts = ProductFacts.of(nutella);
    expect(facts.benefits, ['Vegetarian', 'No gluten']);
    expect(facts.concerns, [
      'Nutri-Score E: lower nutritional quality',
      'Plastic in the packaging'
    ]);
  });

  test('nothing known gives two empty lists, so both boxes hide', () {
    final facts = ProductFacts.of(const Product(barcode: '1', name: 'X'));
    expect(facts.benefits, isEmpty);
    expect(facts.concerns, isEmpty);
  });

  test('a good Nutri-Score is a benefit, and lists stay short', () {
    final facts = ProductFacts.of(const Product(
      barcode: '1',
      name: 'Oats',
      nutriScore: 'a',
      labels: [
        'en:organic',
        'en:eu-organic',
        'en:vegan',
        'en:fair-trade',
        'en:no-additives'
      ],
    ));
    expect(facts.benefits.first, 'Nutri-Score A: good nutritional quality');
    expect(facts.benefits, hasLength(ProductFacts.maxEach));
  });
}
