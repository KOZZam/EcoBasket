import 'package:ecobasket/main.dart';
import 'package:ecobasket/models/green_score.dart';
import 'package:ecobasket/models/product.dart';
import 'package:ecobasket/services/basket_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Screen sizes in points: the smallest supported iPhone (SE), a common
/// iPhone, and a laptop browser window.
const small = Size(320, 568);
const phone = Size(393, 852);
const desktop = Size(1440, 900);

void useScreen(WidgetTester tester, Size size, {double textScale = 1}) {
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = size * 2;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

const oatDrink = Product(
  barcode: '1',
  name: 'Oat drink with a rather long product name',
  brand: 'Brand',
  greenScore: GreenScore.b,
  nutriScore: 'a',
  labels: ['en:organic'],
  packaging: ['en:plastic'],
);

void main() {
  late BasketStore store;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SharedPreferences.resetStatic();
    store = await BasketStore.load();
    await store.add(oatDrink);
    await store.saveCart(shopName: 'Billa am Naschmarkt');
    await store.add(oatDrink);
  });

  /// Opens each main place: Home, My carts, Search, Settings, the basket
  /// and the product page.
  Future<void> visitAll(
      WidgetTester tester, Future<void> Function() check) async {
    await tester.pumpWidget(EcoBasketApp(store: store));
    await tester.pumpAndSettle();
    await check();
    for (final tab in ['My carts', 'Search', 'Settings', 'Home']) {
      await tester.tap(find.byTooltip(tab));
      await tester.pumpAndSettle();
      await check();
    }
    await tester.tap(find.byTooltip('Basket, 1 product'));
    await tester.pumpAndSettle();
    await check();
    await tester.tap(find.text(oatDrink.name));
    await tester.pumpAndSettle();
    await check();
  }

  for (final (name, size, scale) in [
    ('smallest iPhone', small, 1.0),
    ('phone with large text', phone, 2.0),
    ('desktop browser', desktop, 1.0),
  ]) {
    testWidgets('every main screen fits: $name', (tester) async {
      useScreen(tester, size, textScale: scale);
      // Any overflow is reported as an exception and fails the test.
      await visitAll(tester, () async {});
    });
  }

  testWidgets('buttons are labelled and big enough, text has contrast',
      (tester) async {
    // A tall screen, so no text sits hidden behind the navigation bar,
    // where the contrast check would measure the bar instead.
    useScreen(tester, const Size(393, 2400));
    final handle = tester.ensureSemantics();
    await visitAll(tester, () async {
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    });
    handle.dispose();
  });

  testWidgets('on a desktop the app is a centred column with an intro',
      (tester) async {
    useScreen(tester, desktop);
    await tester.pumpWidget(EcoBasketApp(store: store));
    await tester.pumpAndSettle();
    expect(find.textContaining('Works best on your phone'), findsOneWidget);
    expect(find.text('made by A.'), findsOneWidget);
    expect(find.text('Impressum'), findsOneWidget);
    final home = tester.getRect(find.text('Your foodprint'));
    expect(home.center.dx, greaterThan(desktop.width / 2));
  });
}
