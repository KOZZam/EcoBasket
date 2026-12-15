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
    expect(find.text('Scan product'), findsOneWidget);
    expect(find.textContaining('Log'), findsNothing);
    expect(find.textContaining('CO₂'), findsNothing);
  });

  testWidgets('adding a product shows it in the basket with its score',
      (tester) async {
    useIPhoneScreen(tester);
    const product = Product(
        barcode: '1', name: 'Oat drink', greenScore: GreenScore.b);
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: store,
      child: const MaterialApp(home: ProductDetailScreen(product: product)),
    ));
    expect(find.text('Environmental impact: B'), findsOneWidget);
    expect(find.text('Data from Open Food Facts (ODbL)'), findsOneWidget);

    await tester.tap(find.text('Add to basket'));
    await tester.pump();
    expect(store.quantityOf('1'), 1);
    expect(find.text('Added to your basket.'), findsOneWidget);

    await tester.pumpWidget(EcoBasketApp(store: store));
    await tester.tap(find.text('Basket'));
    await tester.pumpAndSettle();
    expect(find.text('Oat drink'), findsOneWidget);
    expect(find.text('100 % rated A or B'), findsOneWidget);
  });

  testWidgets('clear my data asks first, then empties the phone',
      (tester) async {
    useIPhoneScreen(tester);
    await store.add(const Product(barcode: '1', name: 'X'));
    await tester.pumpWidget(EcoBasketApp(store: store));
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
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
}
