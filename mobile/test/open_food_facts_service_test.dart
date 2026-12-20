import 'dart:ui';
import 'dart:io';

import 'package:ecobasket/config/api_config.dart';
import 'package:ecobasket/models/country.dart';
import 'package:ecobasket/models/green_score.dart';
import 'package:ecobasket/models/product.dart';
import 'package:ecobasket/services/open_food_facts_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

String fixture(String name) =>
    File('test/fixtures/off_$name.json').readAsStringSync();

http.Response json(String body, int status) => http.Response(body, status,
    headers: {'content-type': 'application/json; charset=utf-8'});

void main() {
  test('asks API v3 for only the needed fields, with a User-Agent', () async {
    late http.Request sent;
    final service = OpenFoodFactsService(client: MockClient((req) async {
      sent = req;
      return json(fixture('3017620422003'), 200);
    }));

    final product = await service.lookUp('3017620422003');

    expect(product.name, 'Nutella');
    expect(product.greenScore, GreenScore.f);
    expect(sent.url.path, '/api/v3/product/3017620422003');
    expect(sent.url.queryParameters['fields'], contains('ecoscore_grade'));
    expect(sent.headers['User-Agent'], ApiConfig.userAgent);
  });

  test('reads non-ASCII names correctly', () async {
    final service = OpenFoodFactsService(
        client: MockClient((_) async => json(fixture('4099200020136'), 200)));
    expect((await service.lookUp('4099200020136')).name, 'Schafkäse');
  });

  test('404 means product not found', () async {
    final service = OpenFoodFactsService(
        client: MockClient((_) async => json(fixture('not_found'), 404)));
    expect(service.lookUp('0000000000017'), throwsA(isA<ProductNotFound>()));
  });

  test('a product without a name counts as not found', () async {
    final service = OpenFoodFactsService(
        client: MockClient((_) async =>
            json('{"status":"success","product":{"brands":"X"}}', 200)));
    expect(service.lookUp('1'), throwsA(isA<ProductNotFound>()));
  });

  test('429 means too many requests', () async {
    final service = OpenFoodFactsService(
        client: MockClient((_) async => http.Response('', 429)));
    expect(service.lookUp('1'), throwsA(isA<TooManyRequests>()));
  });

  test('network failure means no connection', () async {
    final service = OpenFoodFactsService(
        client: MockClient((_) async => throw http.ClientException('offline')));
    expect(service.lookUp('1'), throwsA(isA<NoConnection>()));
  });

  test('server error or bad body means lookup failed', () async {
    final s500 = OpenFoodFactsService(
        client: MockClient((_) async => http.Response('oops', 500)));
    expect(s500.lookUp('1'), throwsA(isA<LookupFailed>()));

    final notJson = OpenFoodFactsService(
        client: MockClient((_) async => http.Response('<html>', 200)));
    expect(notJson.lookUp('1'), throwsA(isA<LookupFailed>()));
  });

  test('empty barcode is not sent', () async {
    var called = false;
    final service = OpenFoodFactsService(client: MockClient((_) async {
      called = true;
      return http.Response('', 200);
    }));
    await expectLater(service.lookUp('  '), throwsA(isA<ProductNotFound>()));
    expect(called, isFalse);
  });

  group('search', () {
    test('asks the search service once, with the app\'s name', () async {
      late http.Request sent;
      final service = OpenFoodFactsService(client: MockClient((request) async {
        sent = request;
        return http.Response(
            '{"hits": ['
            '{"code": "4311501056820", "product_name": "Hafermilch",'
            ' "brands": ["xx:edeka", "xx:Edeka Bio My Veggie"]},'
            '{"code": "1", "product_name": ""},'
            '{"product_name": "No barcode"}'
            ']}',
            200);
      }));
      final hits = await service.search(' hafermilch ');
      expect(sent.url.host, 'search.openfoodfacts.org');
      expect(
          sent.url.queryParameters['q'],
          '(hafermilch OR hafermilch*) '
          '(countries:"en:austria"^5 OR countries:*)');
      expect(sent.url.queryParameters['langs'], 'de,en');
      expect(sent.headers['User-Agent'], ApiConfig.userAgent);
      expect(hits, hasLength(1));
      expect(hits.single.name, 'Hafermilch');
      expect(hits.single.brand, 'Edeka Bio My Veggie');
    });

    test('an empty query sends nothing', () async {
      final service = OpenFoodFactsService(
          client: MockClient((_) async => fail('should not be called')));
      expect(await service.search('  '), isEmpty);
    });

    test('429 means too many searches', () async {
      final service = OpenFoodFactsService(
          client: MockClient((_) async => http.Response('', 429)));
      expect(service.search('x'), throwsA(isA<TooManyRequests>()));
    });
  });

  group('betterChoices', () {
    const nutella = Product(
      barcode: '3017620422003',
      name: 'Nutella',
      greenScore: GreenScore.f,
      categories: ['en:spreads', 'en:sweet-spreads', 'en:hazelnut-spreads'],
    );

    test('asks for the same category and country, better grades only',
        () async {
      final sent = <Uri>[];
      final service = OpenFoodFactsService(client: MockClient((request) async {
        sent.add(request.url);
        return http.Response(
            '{"hits": ['
            '{"code": "1", "product_name": "Nougat C", "environmental_score_grade": ["c"]},'
            '{"code": "2", "product_name": "Dattel B", "environmental_score_grade": "b"},'
            '{"code": "3017620422003", "product_name": "Nutella itself", "environmental_score_grade": "a"},'
            '{"code": "3", "product_name": "Haselkuss C", "environmental_score_grade": "c"}'
            ']}',
            200);
      }));

      final hits = await service.betterChoices(nutella, Country.austria);

      expect(sent, hasLength(1));
      final q = sent.single.queryParameters['q']!;
      expect(q, contains('categories:"en:hazelnut-spreads"'));
      expect(q, contains('countries:"en:austria"'));
      expect(
          q,
          contains(
              'environmental_score_grade:(a-plus OR a OR b OR c OR d OR e)'));
      expect(sent.single.queryParameters['sort_by'], '-popularity_key');
      // Best grade first, the product itself left out, popularity kept.
      expect(hits.map((h) => h.name), ['Dattel B', 'Nougat C', 'Haselkuss C']);
      expect(hits.first.score, GreenScore.b);

      // The second time comes from the cache.
      await service.betterChoices(nutella, Country.austria);
      expect(sent, hasLength(1));
    });

    test('tries the broader category when the specific one has nothing',
        () async {
      final sent = <String>[];
      final service = OpenFoodFactsService(client: MockClient((request) async {
        sent.add(request.url.queryParameters['q']!);
        return http.Response(
            sent.length == 1
                ? '{"hits": []}'
                : '{"hits": [{"code": "9", "product_name": "Jam", "environmental_score_grade": "a"}]}',
            200);
      }));
      final hits = await service.betterChoices(nutella, Country.austria);
      expect(sent[1], contains('categories:"en:sweet-spreads"'));
      expect(hits.single.name, 'Jam');
    });

    test('nothing to ask for A+ products or without a category', () async {
      final service = OpenFoodFactsService(
          client: MockClient((_) async => fail('should not be called')));
      expect(
          await service.betterChoices(
              const Product(
                  barcode: '1',
                  name: 'X',
                  greenScore: GreenScore.aPlus,
                  categories: ['en:spreads']),
              Country.austria),
          isEmpty);
      expect(
          await service.betterChoices(
              const Product(barcode: '1', name: 'X'), Country.austria),
          isEmpty);
    });
  });

  test('the device language picks the country, Austria otherwise', () {
    expect(Country.fromLocale(const Locale('de', 'DE')).name, 'Germany');
    expect(Country.fromLocale(const Locale('en')).name, 'Austria');
  });
}
