import 'dart:async';

import 'package:ecobasket/models/country.dart';
import 'package:ecobasket/screens/search_screen.dart';
import 'package:ecobasket/services/basket_store.dart';
import 'package:ecobasket/services/open_food_facts_service.dart';
import 'package:ecobasket/services/word_suggestions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const austria = Country.austria;
final france = Country.byCode('FR')!;

http.Response found(String name) =>
    http.Response('{"hits": [{"code": "1", "product_name": "$name"}]}', 200);

String words(http.Request request) =>
    request.url.queryParameters['q']!.split(' (countries').first;

void main() {
  group('the question to the search service', () {
    String? ask(String text) => OpenFoodFactsService.nameQuery(text, austria)
        ?.split(' (countries')
        .first;

    test('the last word can be unfinished', () {
      expect(ask('Haferm'), '(haferm OR haferm*)');
      expect(ask(' manner  Sch'), 'manner (sch OR sch*)');
    });

    test('characters of the search language are left out', () {
      expect(ask('milch ('), '(milch OR milch*)');
      expect(ask('ja! milch*'), 'ja (milch OR milch*)');
      expect(ask('coca-cola'), 'coca (cola OR cola*)');
      expect(ask('salz AND pfeffer'), 'salz and (pfeffer OR pfeffer*)');
      expect(ask("ben & jerry's"), "ben (jerry's OR jerry's*)");
      expect(ask('m&m'), '(m&m OR m&m*)');
      expect(ask(r'a:b "c" [d] {e} ~f ^g \h /i'),
          isNot(contains(RegExp(r'[:"\[\]{}~^\\/]'))));
      expect(ask('müsli'), '(müsli OR müsli*)');
      expect(ask('?!*'), isNull);
    });

    test('a barcode is searched as it is', () {
      expect(ask('4099200029153'), '4099200029153');
    });

    test('products from the chosen country come first', () {
      expect(OpenFoodFactsService.nameQuery('lait', france),
          endsWith('(countries:"en:france"^5 OR countries:*)'));
    });
  });

  group('the limit of Open Food Facts', () {
    test('typing stops searching before the limit, pressing search does not',
        () async {
      var sent = 0;
      var now = DateTime(2026);
      final service = OpenFoodFactsService(
          now: () => now,
          client: MockClient((_) async {
            sent++;
            return found('x');
          }));
      for (var i = 0; i < 20; i++) {
        await service.searchWhileTyping('milch $i');
      }
      expect(sent, OpenFoodFactsService.maxSearchesWhileTyping);
      expect(await service.searchWhileTyping('kaffee'), isNull);
      // Already answered, so it costs nothing.
      expect(await service.searchWhileTyping('milch 1'), hasLength(1));
      expect(await service.search('kaffee'), hasLength(1));

      now = now.add(const Duration(seconds: 61));
      expect(await service.searchWhileTyping('tee'), hasLength(1));
    });

    test('the same words are asked once, also while the answer is on its way',
        () async {
      var sent = 0;
      final answer = Completer<http.Response>();
      final service = OpenFoodFactsService(client: MockClient((_) {
        sent++;
        return answer.future;
      }));
      final typing = service.searchWhileTyping('milch');
      final pressed = service.search('Milch ');
      answer.complete(found('Milch'));
      expect(await typing, hasLength(1));
      expect(await pressed, hasLength(1));
      expect(sent, 1);
    });

    test('a failed search can be tried again', () async {
      var sent = 0;
      final service = OpenFoodFactsService(
          client: MockClient((_) async =>
              ++sent == 1 ? http.Response('', 503) : found('Milch')));
      await expectLater(service.search('milch'), throwsA(isA<LookupFailed>()));
      expect(await service.search('milch'), hasLength(1));
    });
  });

  group('words that complete the typing', () {
    test('start with it, without the typed word itself', () {
      final found = suggestWords('hafer', austria);
      expect(found, contains('Hafermilch'));
      expect(found.length, lessThanOrEqualTo(4));
      expect(
          suggestWords('hafermilch', austria), isNot(contains('Hafermilch')));
    });

    test('umlauts are optional', () {
      expect(suggestWords('mus', austria), contains('Müsli'));
      expect(suggestWords('müs', austria), contains('Müsli'));
    });

    test('are English outside German-speaking countries', () {
      expect(suggestWords('hafer', france), isEmpty);
      expect(suggestWords('yog', france), isNotEmpty);
    });

    test('need two letters', () => expect(suggestWords('h', austria), isEmpty));
  });

  group('the search screen', () {
    late BasketStore store;
    late List<String> sent;
    late Future<http.Response> Function(http.Request) answer;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      SharedPreferences.resetStatic();
      store = await BasketStore.load();
      await store.setCountry(austria);
      sent = [];
      answer = (request) async => found('Product for ${words(request)}');
    });

    Future<void> open(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1179, 2556);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final service = OpenFoodFactsService(client: MockClient((request) {
        sent.add(words(request));
        return answer(request);
      }));
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: store,
        child: MaterialApp(home: SearchScreen(service: service)),
      ));
    }

    const pause = Duration(milliseconds: 600);

    testWidgets('shows words at once and products after a pause',
        (tester) async {
      await open(tester);
      for (final text in ['haf', 'hafe', 'hafer']) {
        await tester.enterText(find.byType(TextField), text);
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('Hafermilch'), findsOneWidget);
      expect(sent, isEmpty);

      await tester.pump(pause);
      await tester.pump();
      expect(sent, ['(hafer OR hafer*)']);
      expect(find.text('Product for (hafer OR hafer*)'), findsOneWidget);
    });

    testWidgets('tapping a word fills it in and searches', (tester) async {
      await open(tester);
      await tester.enterText(find.byType(TextField), 'hafer');
      await tester.pump();
      await tester.tap(find.text('Hafermilch'));
      await tester.pumpAndSettle(pause);
      expect(sent, ['(hafermilch OR hafermilch*)']);
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
          'Hafermilch');
    });

    testWidgets('a late answer to older words is dropped', (tester) async {
      final slow = Completer<http.Response>();
      await open(tester);
      answer = (_) => slow.future;
      await tester.enterText(find.byType(TextField), 'milch');
      await tester.pump(pause);
      answer = (_) async => found('Coffee');
      await tester.enterText(find.byType(TextField), 'kaffee');
      await tester.pump(pause);
      await tester.pump();
      slow.complete(found('Old milk'));
      await tester.pumpAndSettle();
      expect(find.text('Coffee'), findsOneWidget);
      expect(find.text('Old milk'), findsNothing);
    });

    testWidgets('short words and barcodes wait for the search button',
        (tester) async {
      await open(tester);
      for (final text in ['mi', '40992000']) {
        await tester.enterText(find.byType(TextField), text);
        await tester.pump(pause);
      }
      expect(sent, isEmpty);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(sent, ['40992000']);
    });

    testWidgets('a problem while typing is quiet, after search it is not',
        (tester) async {
      await open(tester);
      answer = (_) async => http.Response('', 429);
      await tester.enterText(find.byType(TextField), 'milch');
      await tester.pump(pause);
      await tester.pump();
      expect(find.text('Press search to see products.'), findsOneWidget);
      expect(find.textContaining('Too many'), findsNothing);
      await tester.tap(find.byTooltip('Search'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Too many searches'), findsOneWidget);
    });

    testWidgets('emptying the field clears everything', (tester) async {
      await open(tester);
      await tester.enterText(find.byType(TextField), 'hafer');
      await tester.pump(pause);
      await tester.pump();
      await tester.enterText(find.byType(TextField), '');
      await tester.pump(pause);
      expect(find.textContaining('Product for'), findsNothing);
      expect(find.text('Hafermilch'), findsNothing);
      expect(sent, hasLength(1));
    });

    testWidgets('is accessible with words and products', (tester) async {
      final handle = tester.ensureSemantics();
      await open(tester);
      await tester.enterText(find.byType(TextField), 'hafer');
      await tester.pump(pause);
      await tester.pump();
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    });
  });
}
