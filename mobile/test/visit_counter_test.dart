import 'dart:io';

import 'package:ecobasket/models/country.dart';
import 'package:ecobasket/models/green_score.dart';
import 'package:ecobasket/models/product.dart';
import 'package:ecobasket/screens/cart_screen.dart';
import 'package:ecobasket/screens/product_detail_screen.dart';
import 'package:ecobasket/screens/scanner_screen.dart';
import 'package:ecobasket/screens/search_screen.dart';
import 'package:ecobasket/screens/sign_in_screen.dart';
import 'package:ecobasket/services/account_service.dart';
import 'package:ecobasket/services/basket_store.dart';
import 'package:ecobasket/services/install_device.dart';
import 'package:ecobasket/services/install_service.dart';
import 'package:ecobasket/services/open_food_facts_service.dart';
import 'package:ecobasket/services/visit_counter.dart';
import 'package:ecobasket/widgets/install_hint.dart';
import 'package:ecobasket/widgets/sorting_guide.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'account_test.dart' show FakeBackend;
import 'install_test.dart' show FakeDevice;

const apple = Product(barcode: '1', name: 'Apple', greenScore: GreenScore.a);

http.Response json(String name, int status) => http.Response(
    File('test/fixtures/off_$name.json').readAsStringSync(), status,
    headers: {'content-type': 'application/json; charset=utf-8'});

void main() {
  late List<String> counted;
  late BasketStore store;

  setUp(() async {
    counted = [];
    VisitCounter.send = counted.add;
    SharedPreferences.setMockInitialValues({});
    SharedPreferences.resetStatic();
    store = await BasketStore.load();
    await store.setCountry(Country.austria);
  });
  tearDown(VisitCounter.reset);

  Future<void> open(WidgetTester tester, Widget screen,
      {AccountService? account, InstallService? install}) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: store),
        ChangeNotifierProvider.value(
            value: account ?? AccountService(store, null)),
        ChangeNotifierProvider<InstallService?>.value(value: install),
      ],
      child: MaterialApp(home: Scaffold(body: screen)),
    ));
    await tester.pump();
  }

  group('without GoatCounter', () {
    test('counting does nothing and never throws', () {
      VisitCounter.reset();
      for (final event in VisitEvent.values) {
        expect(() => VisitCounter.count(event), returnsNormally);
      }
    });

    test('a failing counter never breaks the app', () {
      VisitCounter.send = (_) => throw StateError('blocked');
      expect(() => VisitCounter.count(VisitEvent.scan), returnsNormally);
    });

    test('events are plain names, nothing about the person or product', () {
      expect(VisitEvent.values.map((e) => e.path), [
        'scan',
        'product-found',
        'product-not-found',
        'add-to-basket',
        'save-cart',
        'search',
        'sorting-guide',
        'install',
        'sign-in',
      ]);
    });
  });

  group('each event is counted once from its screen', () {
    Future<void> scan(WidgetTester tester, String answer, int status) async {
      final service = OpenFoodFactsService(
          client: MockClient((_) async => json(answer, status)));
      await open(tester, ScannerScreen(service: service));
      await tester.tap(find.byTooltip('Type barcode'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '4099200020136');
      await tester.tap(find.text('Look up'));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    testWidgets('scan and product-found', (tester) async {
      await scan(tester, '4099200020136', 200);
      expect(counted, ['scan', 'product-found']);
      expect(counted.join(), isNot(contains('4099200020136')));
      // Let the scanner's timers run out.
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets('scan and product-not-found', (tester) async {
      await scan(tester, 'not_found', 404);
      expect(counted, ['scan', 'product-not-found']);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets('add-to-basket', (tester) async {
      final service = OpenFoodFactsService(
          client: MockClient((_) async => http.Response('{}', 500)));
      await open(tester, ProductDetailScreen(product: apple, service: service));
      await tester.ensureVisible(find.text('Add to basket'));
      await tester.tap(find.text('Add to basket'));
      await tester.pumpAndSettle();
      expect(counted, ['add-to-basket']);
    });

    testWidgets('save-cart', (tester) async {
      await store.add(apple);
      await open(tester, const CartScreen());
      await tester.tap(find.text('FINISH SHOPPING'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save cart'));
      await tester.pumpAndSettle();
      expect(counted, ['save-cart']);
    });

    testWidgets('search, once however much is typed', (tester) async {
      final service = OpenFoodFactsService(
          client: MockClient((_) async => http.Response(
              '{"hits": [{"code": "1", "product_name": "Oat milk"}]}', 200)));
      await open(tester, SearchScreen(service: service));
      await tester.enterText(find.byType(TextField), 'hafer');
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'hafermilch');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump();
      expect(counted, ['search']);
    });

    testWidgets('sorting-guide', (tester) async {
      await open(
          tester,
          Builder(
              builder: (context) => TextButton(
                  onPressed: () => showSortingGuide(context),
                  child: const Text('Guide'))));
      await tester.tap(find.text('Guide'));
      await tester.pumpAndSettle();
      expect(counted, ['sorting-guide']);
    });

    testWidgets('install', (tester) async {
      final install = InstallService(
          FakeDevice(InstallWay.desktopChromium, canPrompt: true),
          await SharedPreferences.getInstance());
      await open(
          tester,
          Builder(
              builder: (context) => TextButton(
                  onPressed: () => startInstall(context),
                  child: const Text('Install'))),
          install: install);
      await tester.tap(find.text('Install'));
      await tester.pumpAndSettle();
      expect(counted, ['install']);
    });

    testWidgets('sign-in, only when the code is accepted', (tester) async {
      final account = AccountService(store, FakeBackend());
      await account.start();
      await open(
          tester,
          Builder(
              builder: (context) => TextButton(
                  onPressed: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const SignInScreen())),
                  child: const Text('Open'))),
          account: account);
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'test@example.com');
      await tester.tap(find.text('Send me a code'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '000000');
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();
      expect(counted, isEmpty);
      await tester.enterText(find.byType(TextField), '123456');
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();
      expect(counted, ['sign-in']);
    });
  });
}
