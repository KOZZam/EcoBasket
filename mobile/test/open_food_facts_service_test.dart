import 'dart:io';

import 'package:ecobasket/config/api_config.dart';
import 'package:ecobasket/models/green_score.dart';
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
      final service = OpenFoodFactsService(
          client: MockClient((request) async {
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
      expect(sent.url.queryParameters['q'], 'hafermilch');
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
}
