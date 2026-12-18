import 'dart:async';

import 'package:ecobasket/main.dart';
import 'package:ecobasket/models/basket.dart';
import 'package:ecobasket/models/green_score.dart';
import 'package:ecobasket/models/product.dart';
import 'package:ecobasket/services/account_backend.dart';
import 'package:ecobasket/services/account_service.dart';
import 'package:ecobasket/services/basket_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// An account server in memory.
class FakeBackend implements AccountBackend {
  String? email;
  final _changes = StreamController<String?>.broadcast();
  CloudData state = const CloudData();
  final carts = <String, SavedCart>{};
  int pushes = 0;
  bool deleted = false;

  @override
  String? get currentEmail => email;
  @override
  Stream<String?> get emailChanges => _changes.stream;

  @override
  Future<void> sendCode(String email) async {}

  @override
  Future<void> verifyCode(String email, String code) async {
    if (code != '123456') throw const AccountError('That code is wrong.');
    this.email = email;
    _changes.add(email);
  }

  @override
  Future<void> signOut() async {
    email = null;
    _changes.add(null);
  }

  @override
  Future<void> deleteAccount() async {
    deleted = true;
    state = const CloudData();
    carts.clear();
    await signOut();
  }

  @override
  Future<CloudData> pull() async => CloudData(
        basket: state.basket,
        history: state.history,
        country: state.country,
        changedAt: state.changedAt,
        savedCarts: carts.values.toList(),
      );

  @override
  Future<void> pushState(CloudData data) async {
    pushes++;
    state = data;
  }

  @override
  Future<void> upsertCarts(List<SavedCart> list) async {
    for (final c in list) {
      carts[c.id] = c;
    }
  }

  @override
  Future<void> deleteCarts(List<String> ids) async => ids.forEach(carts.remove);
}

const apple = Product(barcode: '1', name: 'Apple', greenScore: GreenScore.a);
const pear = Product(barcode: '2', name: 'Pear', greenScore: GreenScore.b);

SavedCart cart(String id, DateTime at) =>
    SavedCart(id: id, savedAt: at, items: const [BasketItem(product: apple)]);

Future<BasketStore> freshStore() async {
  SharedPreferences.setMockInitialValues({});
  SharedPreferences.resetStatic();
  return BasketStore.load();
}

void main() {
  setUp(() => AccountService.pushDelay = Duration.zero);

  test('signing in keeps this device\'s carts and adds the account\'s',
      () async {
    final store = await freshStore();
    await store.add(apple);
    await store.saveCart(now: DateTime(2026, 12, 1));
    final backend = FakeBackend()
      ..carts['old'] = cart('old', DateTime(2026, 11, 1))
      ..state = CloudData(
          basket: const [BasketItem(product: pear, quantity: 2)],
          changedAt: DateTime(2026, 11, 1));
    final account = AccountService(store, backend);
    await account.start();

    await account.verifyCode('a@example.com', '123456');

    expect(account.signedIn, isTrue);
    expect(account.status, SyncStatus.synced);
    expect(store.savedCarts.map((c) => c.id), hasLength(2));
    expect(backend.carts, hasLength(2), reason: 'the local cart was uploaded');
    expect(store.basket.single.product.name, 'Pear');
    expect(store.choiceStats(now: DateTime(2026, 12, 2)).allTime.rated, 2);
  });

  test('a wrong code says so and signs nobody in', () async {
    final account = AccountService(await freshStore(), FakeBackend());
    await expectLater(account.verifyCode('a@example.com', '000000'),
        throwsA(isA<AccountError>()));
    expect(account.signedIn, isFalse);
  });

  test('changes go to the account, deleted carts too', () async {
    final store = await freshStore();
    final backend = FakeBackend();
    final account = AccountService(store, backend);
    await account.verifyCode('a@example.com', '123456');

    await store.add(apple);
    final saved = await store.saveCart();
    await pumpEventQueue();
    expect(backend.carts.keys, [saved!.id]);

    await store.deleteSavedCart(saved.id);
    await pumpEventQueue();
    expect(backend.carts, isEmpty);
  });

  test('a cart deleted on another device goes here too', () async {
    final store = await freshStore();
    final backend = FakeBackend()
      ..carts['a'] = cart('a', DateTime(2026, 10, 1))
      ..carts['b'] = cart('b', DateTime(2026, 11, 1));
    await AccountService(store, backend).verifyCode('a@example.com', '123456');
    expect(store.savedCarts, hasLength(2));

    // Another device deletes "a"; this one opens the app again later.
    backend.carts.remove('a');
    final again = AccountService(store, backend);
    await again.start();
    expect(store.savedCarts.map((c) => c.id), ['b']);
  });

  test('the newer basket wins after the first sync', () async {
    final store = await freshStore();
    final backend = FakeBackend();
    await AccountService(store, backend).verifyCode('a@example.com', '123456');

    backend.state = CloudData(
      basket: const [BasketItem(product: pear)],
      changedAt: DateTime.now().toUtc().add(const Duration(minutes: 1)),
    );
    await AccountService(store, backend).start();
    expect(store.basket.single.product.name, 'Pear');
  });

  test('signing out keeps the account and empties this device', () async {
    final store = await freshStore();
    final backend = FakeBackend();
    final account = AccountService(store, backend);
    await account.verifyCode('a@example.com', '123456');
    await store.add(apple);
    await store.saveCart();

    await account.signOut();

    expect(account.signedIn, isFalse);
    expect(store.savedCarts, isEmpty);
    expect(backend.carts, hasLength(1));
  });

  test('deleting the account removes it and this device\'s data', () async {
    final store = await freshStore();
    final backend = FakeBackend();
    final account = AccountService(store, backend);
    await account.verifyCode('a@example.com', '123456');
    await store.add(apple);
    await store.saveCart();
    await pumpEventQueue();

    await account.deleteAccount();

    expect(backend.deleted, isTrue);
    expect(backend.carts, isEmpty);
    expect(store.savedCarts, isEmpty);
  });

  test('a failed save says so and works on "Try again"', () async {
    final store = await freshStore();
    final backend = _FlakyBackend();
    final account = AccountService(store, backend);
    await account.verifyCode('a@example.com', '123456');
    expect(account.status, SyncStatus.failed);
    backend.failing = false;
    await account.retry();
    expect(account.status, SyncStatus.synced);
  });

  testWidgets('Settings: sign in with an emailed code', (tester) async {
    tester.view.physicalSize = const Size(393, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = await freshStore();
    final account = AccountService(store, FakeBackend());
    await tester.pumpWidget(EcoBasketApp(store: store, account: account));

    expect(find.text('Sign in to keep your figures'), findsOneWidget);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Your account'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'a@example.com');
    await tester.tap(find.text('Send me a code'));
    await tester.pumpAndSettle();
    expect(
        find.textContaining('We sent a code to a@example.com'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '123456');
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Signed in as a@example.com'), findsOneWidget);
    expect(find.text('Delete my account'), findsOneWidget);
  });

  for (final (name, size, scale) in [
    // Tall, so nothing sits behind the navigation bar (see
    // accessibility_test); the width is what can make text overflow.
    ('smallest iPhone', const Size(320, 4000), 1.0),
    ('large text', const Size(393, 4000), 2.0),
  ]) {
    testWidgets('account screens fit and are accessible: $name',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final handle = tester.ensureSemantics();
      Future<void> check() async {
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
      }

      final store = await freshStore();
      final account = AccountService(store, FakeBackend());
      await tester.pumpWidget(EcoBasketApp(store: store, account: account));
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Your account'), 200,
          scrollable: find.byType(Scrollable).first);
      await check();

      await tester.ensureVisible(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();
      await check();
      await tester.enterText(find.byType(TextField), 'a@example.com');
      await tester.tap(find.text('Send me a code'));
      await tester.pumpAndSettle();
      await check();
      await tester.enterText(find.byType(TextField), '123456');
      await tester.ensureVisible(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Delete my account'), 200,
          scrollable: find.byType(Scrollable).first);
      await check();
      handle.dispose();
    });
  }

  testWidgets('without an account server there is no account option',
      (tester) async {
    final store = await freshStore();
    await tester.pumpWidget(EcoBasketApp(store: store));
    expect(find.text('Sign in to keep your figures'), findsNothing);
  });
}

class _FlakyBackend extends FakeBackend {
  bool failing = true;

  @override
  Future<void> pushState(CloudData data) async {
    if (failing) throw Exception('offline');
    await super.pushState(data);
  }
}
