import 'dart:async';
import 'dart:collection';

import 'package:ecobasket/main.dart';
import 'package:ecobasket/models/basket.dart';
import 'package:ecobasket/models/green_score.dart';
import 'package:ecobasket/models/product.dart';
import 'package:ecobasket/screens/cart_screen.dart';
import 'package:ecobasket/services/account_backend.dart';
import 'package:ecobasket/services/account_service.dart';
import 'package:ecobasket/services/basket_store.dart';
import 'package:ecobasket/services/supabase_backend.dart';
import 'package:ecobasket/services/sync_rules.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
// Comes with shared_preferences; only the in-memory store is used.
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

import 'sync_server_test.dart' show QuotaStore;
import 'sync_table.dart';

/// The account's data as one snapshot, for describing an account in tests.
class CloudData {
  const CloudData({
    this.basket = const [],
    this.history = const [],
    this.country,
    this.changedAt,
  });

  final List<BasketItem> basket;
  final List<ScanRecord> history;
  final String? country;

  /// Not used by sync v2; kept so the tests read as before.
  final DateTime? changedAt;
}

/// An account server in memory, with the rows and rules of
/// supabase/sync-v2.sql (see sync_table.dart).
class FakeBackend implements AccountBackend {
  String? email;
  final _changes = StreamController<String?>.broadcast();
  final table = SyncTable();
  late final carts = _Carts(table);
  int pushes = 0;
  bool deleted = false;

  /// The account's basket, history and country.
  CloudData get state => CloudData(
        basket: [
          for (final e in _live(SyncKind.basket)) BasketItem.fromJson(e)
        ],
        history: [for (final e in _live(SyncKind.scan)) ScanRecord.fromJson(e)],
        country: _live(SyncKind.country).firstOrNull?['code'] as String?,
      );

  /// Another device makes the account's basket, history and country these.
  set state(CloudData data) {
    void replace(SyncKind kind, Map<String, Map<String, dynamic>> wanted) {
      for (final e in table.rows.values.toList()) {
        if (e.kind == kind && e.value != null && !wanted.containsKey(e.key)) {
          table.write(kind, e.key, null);
        }
      }
      wanted.forEach((key, value) => table.write(kind, key, value));
    }

    replace(SyncKind.basket,
        {for (final i in data.basket) i.product.barcode: i.toJson()});
    replace(SyncKind.scan,
        {for (final r in data.history) r.product.barcode: r.toJson()});
    replace(SyncKind.country, {
      if (data.country case final c?) 'country': {'code': c}
    });
  }

  Iterable<Map<String, dynamic>> _live(SyncKind kind) => [
        for (final e in table.rows.values)
          if (e.kind == kind && e.value != null) e.value!
      ];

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
  Future<List<SyncEntry>> clearAccount(ClearScope scope) async =>
      table.clear(scope);

  @override
  Future<void> deleteAccount() async {
    deleted = true;
    table.rows.clear();
    await signOut();
  }

  @override
  Future<SyncPage> pullChanges(int since, {required int limit}) async {
    final rows = table.since(since, limit);
    return SyncPage(rows, rows.lastOrNull?.rev);
  }

  @override
  Future<List<SyncEntry>> pushChanges(List<SyncChange> changes) async {
    pushes++;
    return table.push(changes);
  }
}

/// The account's saved carts, by id, as a map that writes rows.
class _Carts extends MapBase<String, SavedCart> {
  _Carts(this._table);
  final SyncTable _table;

  @override
  SavedCart? operator [](Object? key) {
    final v = _table.rows[SyncEntry.idOf(SyncKind.cart, '$key')]?.value;
    return v == null ? null : SavedCart.fromJson(v);
  }

  @override
  void operator []=(String key, SavedCart value) =>
      _table.write(SyncKind.cart, key, value.toJson());

  @override
  void clear() => keys.toList().forEach(remove);

  @override
  Iterable<String> get keys => [
        for (final e in _table.rows.values)
          if (e.kind == SyncKind.cart && e.value != null) e.key
      ];

  @override
  SavedCart? remove(Object? key) {
    final old = this[key];
    if (old != null) _table.write(SyncKind.cart, '$key', null);
    return old;
  }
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

  test('a link cannot sign anyone in', () {
    expect(SupabaseBackend.authOptions.detectSessionInUri, isFalse);
  });

  group('signing out', () {
    late BasketStore store;
    late _FlakyBackend backend;
    late AccountService account;

    setUp(() async {
      store = await freshStore();
      backend = _FlakyBackend()..failing = false;
      account = AccountService(store, backend);
      await account.verifyCode('a@example.com', '123456');
    });

    test('keeps everything when the last changes cannot be saved', () async {
      backend.failing = true;
      await store.add(apple);
      await store.saveCart();
      await expectLater(account.signOut(), throwsA(isA<UnsavedChanges>()));
      expect(account.signedIn, isTrue);
      expect(store.savedCarts, hasLength(1));

      // Still saving: once the connection is back, nothing is lost.
      backend.failing = false;
      await account.signOut();
      expect(backend.carts, hasLength(1));
      expect(store.savedCarts, isEmpty);
    });

    test('can discard the changes', () async {
      backend.failing = true;
      await store.add(apple);
      await account.signOut(discardUnsaved: true);
      expect(account.signedIn, isFalse);
      expect(store.basket, isEmpty);
      expect(store.owner, isNull);
    });

    test('works without a connection when everything is saved', () async {
      await store.add(apple);
      await pumpEventQueue();
      backend.failing = true;
      await account.signOut();
      expect(store.basket, isEmpty);
    });

    testWidgets('does not wait forever for a save that hangs', (tester) async {
      backend.hang = true;
      await store.add(apple);
      await tester.pump(const Duration(seconds: 1));
      Object? error;
      unawaited(account.signOut().catchError((Object e) {
        error = e;
      }));
      await tester.pump(const Duration(seconds: 11));
      expect(error, isA<UnsavedChanges>());
      expect(store.basket, hasLength(1));
    });

    test('during the first load leaves nothing behind', () async {
      backend.state = CloudData(
          basket: const [BasketItem(product: apple)],
          changedAt: DateTime(2030));
      backend.slowPull = Completer();
      final reopened = AccountService(store, backend);
      unawaited(reopened.start());
      await pumpEventQueue();
      await reopened.signOut();
      backend.slowPull!.complete();
      await pumpEventQueue();
      expect(store.basket, isEmpty);
      expect(store.owner, isNull);
    });
  });

  test('the next person does not get the data of a session that just ended',
      () async {
    final store = await freshStore();
    await AccountService(store, FakeBackend())
        .verifyCode('anne@example.com', '123456');
    await store.add(apple);

    final bens = FakeBackend()
      ..state = CloudData(
          basket: const [BasketItem(product: pear)],
          changedAt: DateTime.utc(2026, 12, 1));
    await AccountService(store, bens).verifyCode('ben@example.com', '123456');
    expect(bens.state.basket.single.product.name, 'Pear');
    expect(store.basket.single.product.name, 'Pear');
  });

  test('the same person keeps unsaved changes when signing in again', () async {
    final store = await freshStore();
    final backend = FakeBackend();
    await AccountService(store, backend).verifyCode('a@example.com', '123456');
    backend.email = null;
    await store.add(apple);
    await AccountService(store, backend).verifyCode('a@example.com', '123456');
    expect(backend.state.basket.single.product.name, 'Apple');
  });

  test('a failed "Delete my account" keeps saving', () async {
    final store = await freshStore();
    final backend = _FlakyBackend()..failing = false;
    final account = AccountService(store, backend);
    await account.verifyCode('a@example.com', '123456');
    backend.failing = true;
    await expectLater(account.deleteAccount(), throwsException);
    backend.failing = false;
    await store.add(apple);
    await store.saveCart();
    await pumpEventQueue();
    expect(backend.carts, hasLength(1));
  });

  testWidgets('Settings: signing out asks again before changes are lost',
      (tester) async {
    tester.view.physicalSize = const Size(393, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = await freshStore();
    final backend = _FlakyBackend()..failing = false;
    final account = AccountService(store, backend);
    await account.verifyCode('a@example.com', '123456');
    await tester.pumpWidget(EcoBasketApp(store: store, account: account));
    backend.failing = true;
    await store.add(apple);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();

    Future<void> signOut() async {
      await tester.tap(find.text('Sign out'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Sign out').last);
      await tester.pumpAndSettle();
      expect(find.text('Some changes aren\'t saved'), findsOneWidget);
    }

    await signOut();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(account.signedIn, isTrue);
    expect(store.basket, hasLength(1));

    await signOut();
    await tester.tap(find.text('Sign out anyway'));
    await tester.pumpAndSettle();
    expect(account.signedIn, isFalse);
    expect(store.basket, isEmpty);
  });

  testWidgets('Settings: "Clear my data" empties the account too',
      (tester) async {
    tester.view.physicalSize = const Size(393, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = await freshStore();
    final backend = FakeBackend();
    // A row this version can't read, so the device never records it.
    backend.table.write(SyncKind.scan, '9', {
      'product': {'barcode': '9'}
    });
    final account = AccountService(store, backend);
    await account.verifyCode('a@example.com', '123456');
    await tester.pumpWidget(EcoBasketApp(store: store, account: account));
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear my data'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();

    expect(backend.table.rows['scan:9']!.value, isNull);
    account.dispose();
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

  group('full browser storage is said in Settings', () {
    final message = find.textContaining('storage for EcoBasket is full');

    /// A device whose storage can be filled by lowering the quota.
    Future<(BasketStore, QuotaStore)> quotaDevice() async {
      final storage = QuotaStore();
      SharedPreferences.resetStatic();
      SharedPreferencesStorePlatform.instance = storage;
      return (await BasketStore.load(), storage);
    }

    Future<void> openSettings(
        WidgetTester tester, BasketStore store, AccountService account) async {
      // Tall, so the whole Settings list is built.
      tester.view.physicalSize = const Size(393, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(EcoBasketApp(store: store, account: account));
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
    }

    testWidgets('when rows from the account cannot be stored', (tester) async {
      final (store, storage) = await quotaDevice();
      final backend = FakeBackend();
      final account = AccountService(store, backend);
      await account.verifyCode('a@example.com', '123456');
      await openSettings(tester, store, account);
      expect(message, findsNothing);

      // Another device saves a cart; this one has no room for it.
      storage.quota = storage.used + 5;
      backend.carts['old'] = cart('old', DateTime(2026, 11, 1));
      await account.retry();
      await tester.pumpAndSettle();

      expect(message, findsOneWidget);
      account.dispose();
    });

    testWidgets('when a finished cart cannot be saved', (tester) async {
      final (store, storage) = await quotaDevice();
      await store.add(apple);
      await tester.pumpWidget(ChangeNotifierProvider.value(
          value: store, child: const MaterialApp(home: CartScreen())));
      storage.quota = storage.used + 5;

      await tester.tap(find.text('FINISH SHOPPING'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save cart'));
      await tester.pumpAndSettle();

      expect(
          find.descendant(
              of: find.byType(SnackBar),
              matching: find.textContaining('The cart couldn\'t be saved')),
          findsOneWidget);
      expect(store.basket, hasLength(1));
      expect(store.savedCarts, isEmpty);
    });

    testWidgets('when a past year cannot be folded, without signing in',
        (tester) async {
      final (store, storage) = await quotaDevice();
      await store.add(apple);
      await store.saveCart(now: DateTime(2025, 5, 1));
      storage.quota = storage.used + 5;
      await store.archivePastYears(now: DateTime(2026, 1, 2));
      expect(store.savedCarts, hasLength(1));
      final account = AccountService(store, FakeBackend());

      await openSettings(tester, store, account);

      expect(find.text('Sign in'), findsOneWidget);
      expect(message, findsOneWidget);
    });
  });

  testWidgets('without an account server there is no account option',
      (tester) async {
    final store = await freshStore();
    await tester.pumpWidget(EcoBasketApp(store: store));
    expect(find.text('Sign in to keep your figures'), findsNothing);
  });
}

class _FlakyBackend extends FakeBackend {
  /// No connection: fetching and saving fail.
  bool failing = true;

  /// Saves never finish, as on a very bad connection.
  bool hang = false;
  Completer<void>? slowPull;

  @override
  Future<SyncPage> pullChanges(int since, {required int limit}) async {
    if (failing) throw Exception('offline');
    final page = await super.pullChanges(since, limit: limit);
    await slowPull?.future;
    return page;
  }

  @override
  Future<List<SyncEntry>> pushChanges(List<SyncChange> changes) async {
    if (hang) await Completer<void>().future;
    if (failing) throw Exception('offline');
    return super.pushChanges(changes);
  }

  @override
  Future<List<SyncEntry>> clearAccount(ClearScope scope) async {
    if (failing) throw Exception('offline');
    return super.clearAccount(scope);
  }

  @override
  Future<void> deleteAccount() async {
    if (failing) throw Exception('offline');
    await super.deleteAccount();
  }
}
