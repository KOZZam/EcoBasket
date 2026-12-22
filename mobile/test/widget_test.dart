import 'package:ecobasket/main.dart';
import 'package:ecobasket/models/green_score.dart';
import 'package:ecobasket/models/product.dart';
import 'package:ecobasket/screens/product_detail_screen.dart';
import 'package:ecobasket/services/basket_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// An iPhone 15 sized screen (393 × 852 points).
void useIPhoneScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(1179, 2556);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

void main() {
  late BasketStore store;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SharedPreferences.resetStatic();
    store = await BasketStore.load();
  });

  testWidgets('a fresh install opens on Home, with no login', (tester) async {
    useIPhoneScreen(tester);
    await tester.pumpWidget(EcoBasketApp(store: store));
    expect(find.text('Your foodprint'), findsOneWidget);
    // Left to right, with Home in the middle.
    final places = ['Search', 'Scan', 'Home', 'My carts', 'Settings'];
    final centers = [
      for (final place in places) tester.getCenter(find.byTooltip(place)).dx
    ];
    expect(centers, [...centers]..sort());
    expect(centers[2], closeTo(393 / 2, 1));
    expect(find.textContaining('Log'), findsNothing);
    expect(find.textContaining('CO₂'), findsNothing);
  });

  testWidgets('Home says what a good choice is, before and after saving',
      (tester) async {
    useIPhoneScreen(tester);
    await tester.pumpWidget(EcoBasketApp(store: store));
    expect(find.textContaining('Green-Score of A+, A or B'), findsOneWidget);

    await store.add(
        const Product(barcode: '1', name: 'Oat', greenScore: GreenScore.b));
    await store.saveCart();
    await tester.pumpWidget(EcoBasketApp(store: store));
    await tester.pump();
    expect(find.textContaining('Green-Score of A+, A or B'), findsOneWidget);
    expect(find.textContaining('not rated are left out'), findsOneWidget);
  });

  testWidgets('adding a product shows it in the basket with its score',
      (tester) async {
    useIPhoneScreen(tester);
    const product =
        Product(barcode: '1', name: 'Oat drink', greenScore: GreenScore.b);
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: store,
      child: const MaterialApp(home: ProductDetailScreen(product: product)),
    ));
    expect(find.text('Green-Score B'), findsOneWidget);
    expect(find.text('Data from Open Food Facts (ODbL)'), findsOneWidget);

    await tester.tap(find.text('Add to basket'));
    await tester.pumpAndSettle();
    expect(store.quantityOf('1'), 1);
    expect(find.text('Added to your basket'), findsOneWidget);
    expect(find.text('Good choice: Green-Score B'), findsOneWidget);

    await tester.pumpWidget(EcoBasketApp(store: store));
    await tester.tap(find.byTooltip('Basket, 1 product'));
    await tester.pumpAndSettle();
    expect(find.text('Cart (1)'), findsOneWidget);
    expect(find.text('Oat drink'), findsOneWidget);
    expect(find.text('100 % rated A or B'), findsOneWidget);
  });

  testWidgets('clear my data asks first, then empties the phone',
      (tester) async {
    useIPhoneScreen(tester);
    await store.add(const Product(barcode: '1', name: 'X'));
    await tester.pumpWidget(EcoBasketApp(store: store));
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Made by A.'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Impressum'), 200,
        scrollable: find.byType(Scrollable).first);
    // The test machine's language is en-US.
    expect(find.text('United States'), findsOneWidget);
    expect(find.text('Privacy policy'), findsOneWidget);
    await tester.ensureVisible(find.text('Clear my data'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear my data'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(store.basketCount, 1);

    await tester.tap(find.text('Clear my data'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();
    expect(store.basketCount, 0);
  });

  testWidgets('finishing shopping saves the cart and celebrates',
      (tester) async {
    useIPhoneScreen(tester);
    await store.add(const Product(
        barcode: '1', name: 'Oat drink', greenScore: GreenScore.a));
    await store.add(const Product(
        barcode: '2', name: 'Chocolate', greenScore: GreenScore.e));
    await tester.pumpWidget(EcoBasketApp(store: store));
    await tester.tap(find.byTooltip('Basket, 2 products'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('FINISH SHOPPING'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Billa');
    await tester.tap(find.text('Save cart'));
    await tester.pumpAndSettle();

    expect(find.text('Splendid!'), findsOneWidget);
    expect(find.text('50 %'), findsOneWidget);
    expect(store.basketCount, 0);

    await tester.tap(find.byTooltip('Home'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('My carts'));
    await tester.pumpAndSettle();
    expect(find.text('Billa'), findsOneWidget);
    expect(find.text('50 % A or B'), findsOneWidget);
  });
}
