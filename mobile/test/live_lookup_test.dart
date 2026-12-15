/// Plan task 1.1 check, against the real Open Food Facts site.
///
/// Skipped by default so `flutter test` works offline. Run with:
///   flutter test test/live_lookup_test.dart --dart-define=LIVE=true
/// Uses staging unless you add --dart-define=OFF_ENV=prod.
@Tags(['live'])
library;

import 'package:ecobasket/services/open_food_facts_service.dart';
import 'package:flutter_test/flutter_test.dart';

const live = bool.fromEnvironment('LIVE');

void main() {
  final service = OpenFoodFactsService();

  for (final (barcode, name) in [
    ('3017620422003', 'Nutella'),
    ('9009700314135', 'mineral water'),
    ('4099200020136', 'Schafkäse'),
  ]) {
    test('$name ($barcode) returns a name and brand', () async {
      final p = await service.lookUp(barcode);
      expect(p.name, isNotEmpty);
      expect(p.brand, isNotNull);
      // ignore: avoid_print
      print('$barcode: ${p.name} | ${p.brand} | ${p.greenScore.label}');
    }, skip: live ? false : 'live test: pass --dart-define=LIVE=true');
  }
}
