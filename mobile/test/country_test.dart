import 'dart:convert';
import 'dart:io';

import 'package:ecobasket/models/country.dart';
import 'package:ecobasket/services/basket_store.dart';
import 'package:ecobasket/services/country_borders.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('CountryBorders, with the bundled borders', () {
    final borders = CountryBorders.fromJson(
        jsonDecode(File('assets/data/country_borders.json').readAsStringSync())
            as Map<String, dynamic>);

    // City centres, including some close to a border.
    for (final (place, lat, lon, code) in [
      ('Vienna', 48.2082, 16.3738, 'AT'),
      ('Salzburg', 47.8095, 13.0550, 'AT'),
      ('Bregenz', 47.5031, 9.7471, 'AT'),
      ('Munich', 48.1351, 11.5820, 'DE'),
      ('Zurich', 47.3769, 8.5417, 'CH'),
      ('Bratislava', 48.1486, 17.1077, 'SK'),
      ('Ljubljana', 46.0569, 14.5058, 'SI'),
      ('Milan', 45.4642, 9.1900, 'IT'),
      ('Paris', 48.8566, 2.3522, 'FR'),
      ('London', 51.5074, -0.1278, 'GB'),
      ('New York', 40.7128, -74.0060, 'US'),
      ('Toronto', 43.6532, -79.3832, 'CA'),
      ('Chicago', 41.8781, -87.6298, 'US'),
      ('Hamburg harbour', 53.5461, 9.9661, 'DE'),
    ]) {
      test('$place is in $code', () {
        expect(borders.at(lat, lon)?.code, code);
      });
    }

    test('the sea and countries we don\'t list are nowhere', () {
      expect(borders.at(45.0, -30.0), isNull); // Atlantic
      expect(borders.at(35.6762, 139.6503), isNull); // Tokyo
    });
  });

  test('time zones name their country', () {
    expect(Country.fromTimeZone('Europe/Vienna'), Country.austria);
    expect(Country.fromTimeZone('Europe/Berlin')?.name, 'Germany');
    expect(Country.fromTimeZone('Asia/Tokyo'), isNull);
    expect(Country.fromTimeZone(null), isNull);
  });

  test('the store guesses from the time zone until a country is chosen',
      () async {
    SharedPreferences.setMockInitialValues({});
    SharedPreferences.resetStatic();
    final store = await BasketStore.load();
    store.timeZone = () => 'Europe/Berlin';
    expect(store.country.name, 'Germany');
    expect(store.countryChosen, isFalse);

    await store.setCountry(Country.austria);
    expect(store.country, Country.austria);
    expect(store.countryChosen, isTrue);

    await store.clearAll();
    expect(store.countryChosen, isFalse);
  });
}
