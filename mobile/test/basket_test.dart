import 'package:ecobasket/models/basket.dart';
import 'package:ecobasket/models/green_score.dart';
import 'package:ecobasket/models/product.dart';
import 'package:ecobasket/services/basket_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Product product(String barcode, GreenScore score) =>
    Product(barcode: barcode, name: 'P$barcode', greenScore: score);

/// Simulates closing and reopening the app: a fresh SharedPreferences
/// instance reads what the previous one wrote.
Future<BasketStore> reopen() async {
  SharedPreferences.resetStatic();
  return BasketStore.load();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('BasketSummary (plan 2.3)', () {
    test('swapping a D product for an A product improves the result', () {
      final before = BasketSummary.of([
        BasketItem(product: product('1', GreenScore.b)),
        BasketItem(product: product('2', GreenScore.d)),
      ]);
      final after = BasketSummary.of([
        BasketItem(product: product('1', GreenScore.b)),
        BasketItem(product: product('3', GreenScore.a)),
      ]);
      expect(before.goodShare, 0.5);
      expect(after.goodShare, 1.0);
      expect(after.goodShare!, greaterThan(before.goodShare!));
      expect(after.byGrade[GreenScore.d], 0);
      expect(after.byGrade[GreenScore.a], 1);
    });

    test('not rated products are left out and counted apart', () {
      final s = BasketSummary.of([
        BasketItem(product: product('1', GreenScore.a)),
        BasketItem(product: product('2', GreenScore.notApplicable), quantity: 2),
        BasketItem(product: product('3', GreenScore.unknown)),
        BasketItem(product: product('4', GreenScore.e)),
      ]);
      expect(s.rated, 2);
      expect(s.notRated, 3);
      expect(s.goodSharePercent, '50 %');
    });

    test('quantity counts, and A+ is a good choice', () {
      final s = BasketSummary.of([
        BasketItem(product: product('1', GreenScore.aPlus), quantity: 3),
        BasketItem(product: product('2', GreenScore.f)),
      ]);
      expect(s.goodShare, 0.75);
    });

    test('nothing rated: no share, never 0 %', () {
      final s = BasketSummary.of([
        BasketItem(product: product('1', GreenScore.notApplicable)),
      ]);
      expect(s.goodShare, isNull);
      expect(s.goodSharePercent, isNull);
      expect(BasketSummary.of([]).goodShare, isNull);
    });
  });

  group('ChoiceStats', () {
    test('splits saved carts into this month, this year and all time', () {
      SavedCart cart(DateTime at, GreenScore score) => SavedCart(
          id: '$at',
          savedAt: at,
          items: [BasketItem(product: product('$at', score))]);
      final stats = ChoiceStats.of([
        cart(DateTime(2026, 12, 3), GreenScore.a),
        cart(DateTime(2026, 6, 1), GreenScore.e),
        cart(DateTime(2025, 12, 20), GreenScore.e),
      ], now: DateTime(2026, 12, 15));
      expect(stats.thisMonth.goodSharePercent, '100 %');
      expect(stats.thisYear.goodSharePercent, '50 %');
      expect(stats.allTime.goodSharePercent, '33 %');
    });
  });

  group('BasketStore (plan 2.1)', () {
    test('basket, saved carts and history survive reopening the app',
        () async {
      var store = await BasketStore.load();
      await store.add(product('1', GreenScore.a));
      await store.add(product('1', GreenScore.a));
      await store.recordScan(product('1', GreenScore.a));
      await store.add(product('2', GreenScore.d));
      await store.saveCart(shopName: '  Billa  ');
      await store.add(product('3', GreenScore.notApplicable));
      await store.recordScan(product('3', GreenScore.notApplicable));

      store = await reopen();
      expect(store.basket.single.product.barcode, '3');
      expect(store.basket.single.product.greenScore, GreenScore.notApplicable);
      expect(store.savedCarts.single.shopName, 'Billa');
      expect(store.savedCarts.single.items.first.quantity, 2);
      expect(store.history.map((r) => r.product.barcode), ['3', '1']);
    });

    test('add, set quantity and remove', () async {
      final store = await BasketStore.load();
      final p = product('1', GreenScore.c);
      await store.add(p);
      await store.add(p);
      expect(store.basketCount, 2);
      await store.setQuantity(p, 5);
      expect(store.quantityOf('1'), 5);
      await store.setQuantity(p, 0);
      expect(store.basket, isEmpty);
      await store.add(p);
      await store.remove('1');
      expect(store.basket, isEmpty);
    });

    test('saving an empty basket does nothing; saving empties it', () async {
      final store = await BasketStore.load();
      expect(await store.saveCart(), isNull);
      await store.add(product('1', GreenScore.b));
      final cart = await store.saveCart(shopName: ' ');
      expect(cart!.shopName, isNull);
      expect(store.basket, isEmpty);
      expect(store.savedCarts, hasLength(1));
      await store.deleteSavedCart(cart.id);
      expect((await reopen()).savedCarts, isEmpty);
    });

    test('history keeps one entry per product, newest first, limited',
        () async {
      final store = await BasketStore.load();
      for (var i = 0; i < BasketStore.historyLimit + 5; i++) {
        await store.recordScan(product('$i', GreenScore.c));
      }
      await store.recordScan(product('50', GreenScore.c));
      expect(store.history, hasLength(BasketStore.historyLimit));
      expect(store.history.first.product.barcode, '50');
      expect(store.history.where((r) => r.product.barcode == '50'),
          hasLength(1));
    });

    test('clear my data removes everything, also after reopening',
        () async {
      final store = await BasketStore.load();
      await store.add(product('1', GreenScore.a));
      await store.saveCart();
      await store.add(product('2', GreenScore.b));
      await store.recordScan(product('2', GreenScore.b));
      await store.clearAll();
      expect(store.basket, isEmpty);
      final reopened = await reopen();
      expect(reopened.basket, isEmpty);
      expect(reopened.savedCarts, isEmpty);
      expect(reopened.history, isEmpty);
    });

    test('unreadable saved data is dropped instead of crashing', () async {
      SharedPreferences.setMockInitialValues({'basket_v1': 'not json'});
      final store = await reopen();
      expect(store.basket, isEmpty);
    });
  });
}
