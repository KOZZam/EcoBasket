// Account sync on FakeBackend from account_test.dart, which has the rows and
// rules of supabase/sync-v2.sql. The first tests are the proofs of
// .factory/sync-fixes/repro/problem/sync_test.dart, adapted to the row
// interface; each keeps its scenario and its expectation.
import 'dart:async';
import 'dart:convert';

import 'package:ecobasket/models/basket.dart';
import 'package:ecobasket/models/country.dart';
import 'package:ecobasket/models/product.dart';
import 'package:ecobasket/services/account_service.dart';
import 'package:ecobasket/services/basket_store.dart';
import 'package:ecobasket/services/sync_rules.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'account_test.dart'
    show CloudData, FakeBackend, apple, cart, freshStore, pear;

/// FakeBackend with a connection that can be cut.
class NetBackend extends FakeBackend {
  bool offline = false;
  Completer<void>? holdPull;
  Completer<void>? holdPush;

  void _net() {
    if (offline) throw Exception('offline');
  }

  @override
  Future<SyncPage> pullChanges(int since, {required int limit}) async {
    _net();
    final answer = await super.pullChanges(since, limit: limit);
    await holdPull?.future;
    return answer;
  }

  @override
  Future<List<SyncEntry>> pushChanges(List<SyncChange> changes) async {
    _net();
    await holdPush?.future;
    return super.pushChanges(changes);
  }

  @override
  Future<List<SyncEntry>> clearAccount(ClearScope scope) async {
    _net();
    return super.clearAccount(scope);
  }

  @override
  Future<void> deleteAccount() async {
    _net();
    await super.deleteAccount();
  }
}

final _open = <BasketStore, AccountService>{};

/// Opens the app on the device with [store]. Closes it first if it was open.
AccountService open(BasketStore store, NetBackend backend) {
  _open[store]?.dispose();
  return _open[store] = AccountService(store, backend);
}

const mail = 'a@example.com';
const code = '123456';

List<String> names(Iterable<BasketItem> items) =>
    [for (final i in items) i.product.name];

/// Commits a push or a clear, then loses its answer while [lose] is true.
class LostReplyBackend extends NetBackend {
  bool lose = false;

  T _answer<T>(T stored) {
    if (lose) throw Exception('connection lost after the commit');
    return stored;
  }

  @override
  Future<List<SyncEntry>> pushChanges(List<SyncChange> changes) async =>
      _answer(await super.pushChanges(changes));

  @override
  Future<List<SyncEntry>> clearAccount(ClearScope scope) async =>
      _answer(await super.clearAccount(scope));
}

void main() {
  setUp(() => AccountService.pushDelay = Duration.zero);

  test('signout-last-save-fails', () async {
    final store = await freshStore();
    final backend = NetBackend();
    final account = open(store, backend);
    await account.verifyCode(mail, code);
    final statusBefore = account.status;
    backend.offline = true;
    await store.add(apple);
    await store.saveCart();
    Object? told;
    try {
      await account.signOut();
    } catch (e) {
      told = e;
    }
    print('status before sign-out: $statusBefore; error from signOut: $told; '
        'carts on device: ${store.savedCarts.length}; '
        'carts in account: ${backend.carts.length}');
    expect(store.savedCarts.length + backend.carts.length, greaterThan(0));
  });

  test('delete-account-fails-stops-sync', () async {
    final store = await freshStore();
    final backend = NetBackend();
    final account = open(store, backend);
    await account.verifyCode(mail, code);
    backend.offline = true;
    await expectLater(account.deleteAccount(), throwsException);
    backend.offline = false;
    await store.add(apple);
    await store.saveCart();
    await pumpEventQueue();
    final status = account.status;
    final inAccount = backend.carts.length;
    await account.signOut();
    print('status: $status; carts in account: $inAccount; after sign-out, '
        'on device: ${store.savedCarts.length}, '
        'in account: ${backend.carts.length}');
    expect(inAccount, 1);
  });

  test('no-automatic-retry', () async {
    final store = await freshStore();
    final backend = NetBackend();
    await open(store, backend).verifyCode(mail, code);
    // The app opens again without a connection, which then comes back.
    final account = open(store, backend);
    backend.offline = true;
    await account.start();
    backend.offline = false;
    await store.add(apple);
    await store.saveCart();
    await Future<void>.delayed(const Duration(seconds: 5));
    print('status: ${account.status}; carts on device: '
        '${store.savedCarts.length}; in account: ${backend.carts.length}');
    expect(backend.carts, hasLength(1));
  });

  test('older-device-overwrites-newer-basket', () async {
    final backend = NetBackend();
    final storeA = await freshStore();
    final a = open(storeA, backend);
    await a.verifyCode(mail, code);
    final storeB = await freshStore();
    final b = open(storeB, backend);
    await b.verifyCode(mail, code);

    await storeB.add(pear);
    await pumpEventQueue();
    final before = names(backend.state.basket);
    // Device A has been open all the time. It only scans a product.
    await storeA.recordScan(apple);
    await pumpEventQueue();
    final after = names(backend.state.basket);
    await open(storeB, backend).start();
    print('account basket after B adds Pear: $before; after A scans Apple: '
        '$after; on B after it opens again: ${names(storeB.basket)}; '
        'status A: ${a.status}');
    expect(names(storeB.basket), ['Pear']);
  });

  test('offline-scan-drops-other-devices-basket', () async {
    final backend = NetBackend();
    final store = await freshStore();
    await open(store, backend).verifyCode(mail, code);
    // Another device adds Pear. This one scans while the app is opening.
    backend.state = CloudData(
        basket: const [BasketItem(product: pear)],
        changedAt: DateTime.now().toUtc());
    await Future<void>.delayed(const Duration(milliseconds: 5));
    final account = open(store, backend);
    backend.holdPull = Completer();
    final start = account.start();
    await store.recordScan(apple);
    backend.holdPull!.complete();
    await start;
    print('basket on device: ${names(store.basket)}; in account: '
        '${names(backend.state.basket)}; status: ${account.status}');
    expect(names(backend.state.basket), ['Pear']);
  });

  test('fast-clock-undoes-newer-change', () async {
    final backend = NetBackend();
    final storeA = await freshStore();
    final prefsA = await SharedPreferences.getInstance();
    await open(storeA, backend).verifyCode(mail, code);
    // Device A's clock is one hour ahead when it adds Apple.
    await storeA.add(apple);
    await prefsA.setString('state_changed_at_v1',
        DateTime.now().toUtc().add(const Duration(hours: 1)).toIso8601String());
    await open(storeA, backend).start();

    // Later, device B opens, gets Apple and adds Pear.
    final storeB = await freshStore();
    final b = open(storeB, backend);
    await b.verifyCode(mail, code);
    await storeB.add(pear);
    await pumpEventQueue();
    final afterB = names(backend.state.basket);
    // A opens again and changes nothing.
    await open(storeA, backend).start();
    print('account after B: $afterB; after A only opens: '
        '${names(backend.state.basket)}');
    expect(names(backend.state.basket), ['Apple', 'Pear']);
  });

  test('offline-delete-comes-back', () async {
    final store = await freshStore();
    final backend = NetBackend()
      ..carts['old'] = cart('old', DateTime(2026, 11, 1));
    final account = open(store, backend);
    await account.verifyCode(mail, code);
    backend.offline = true;
    await store.deleteSavedCart('old');
    await pumpEventQueue();
    backend.offline = false;
    await account.retry();
    print('status: ${account.status}; carts on device: '
        '${store.savedCarts.map((c) => c.id)}; in account: '
        '${backend.carts.keys}');
    expect(store.savedCarts, isEmpty);
  });

  test('offline-clear-comes-back', () async {
    final store = await freshStore();
    final backend = NetBackend()
      ..carts['old'] = cart('old', DateTime(2026, 11, 1));
    final account = open(store, backend);
    await account.verifyCode(mail, code);
    await store.add(apple);
    await store.recordScan(apple);
    await pumpEventQueue();
    backend.offline = true;
    await store.clearAll();
    await pumpEventQueue();
    final cleared = [store.basket, store.history, store.savedCarts]
        .map((l) => l.length)
        .toList();
    backend.offline = false;
    await open(store, backend).start();
    print('basket, scans, carts after clear: $cleared; after the app opens '
        'again: ${[
      store.basket.length,
      store.history.length,
      store.savedCarts.length
    ]}; '
        'in account: ${[
      backend.state.basket.length,
      backend.state.history.length,
      backend.carts.length
    ]}');
    expect(store.savedCarts, isEmpty);
    expect(store.basket, isEmpty);
  });

  test('cart-saved-during-retry-vanishes', () async {
    final store = await freshStore();
    final backend = NetBackend();
    final account = open(store, backend);
    await account.verifyCode(mail, code);
    backend.offline = true;
    await store.recordScan(pear);
    await pumpEventQueue();
    // "Try again" on a slow connection; the person saves a cart meanwhile.
    backend.offline = false;
    backend.holdPull = Completer();
    final retry = account.retry();
    await store.add(apple);
    final saved = await store.saveCart();
    await pumpEventQueue();
    backend.holdPull!.complete();
    await retry;
    print('saved cart on device: '
        '${store.savedCarts.any((c) => c.id == saved!.id)}; in account: '
        '${backend.carts.containsKey(saved!.id)}; status: ${account.status}');
    expect(store.savedCarts, hasLength(1));
  });

  test('session-ends-then-other-person', () async {
    final store = await freshStore();
    final annes = NetBackend();
    final account = open(store, annes);
    await account.verifyCode('anne@example.com', code);
    await store.add(apple);
    await store.recordScan(apple);
    await pumpEventQueue();
    // The server ends the session; nobody pressed "Sign out".
    await annes.signOut();
    await pumpEventQueue();
    final left = names(store.basket);
    // Another person signs in on this device, with data in their account.
    final bens = NetBackend()
      ..state = CloudData(basket: const [
        BasketItem(product: pear)
      ], history: [
        ScanRecord(product: pear, scannedAt: DateTime(2026, 12, 1))
      ], changedAt: DateTime.utc(2026, 12, 1));
    await open(store, bens).verifyCode('ben@example.com', code);
    print('left on device after the session ended: $left; Ben\'s account '
        'now: basket ${names(bens.state.basket)}, scans '
        '${[for (final r in bens.state.history) r.product.name]}');
    expect(names(bens.state.basket), ['Pear']);
  });

  test('delete-during-save-then-other-account', () async {
    final store = await freshStore();
    final backend = NetBackend();
    final account = open(store, backend);
    await account.verifyCode(mail, code);
    backend.holdPush = Completer();
    await store.add(apple);
    await pumpEventQueue();
    await account.deleteAccount();
    backend.holdPush!.complete();
    await pumpEventQueue();
    print('after delete: unsaved ${store.hasUnsavedChanges}, '
        'status ${account.status}');
    final other = NetBackend()
      ..state = CloudData(
          basket: const [BasketItem(product: pear)],
          changedAt: DateTime.utc(2026, 12, 1));
    await open(store, other).verifyCode('b@example.com', code);
    print('other account basket: ${names(other.state.basket)}');
    expect(names(other.state.basket), ['Pear']);
  });

  // With [fetched], the device has already fetched past its two scans, so no
  // later fetch brings the unreadable one back.
  for (final fetched in [false, true]) {
    test(
        'one-bad-local-scan-empties-account '
        '(scans fetched again: ${!fetched})', () async {
      final store = await freshStore();
      final prefs = await SharedPreferences.getInstance();
      final backend = NetBackend();
      await open(store, backend).verifyCode(mail, code);
      await store.recordScan(pear);
      await store.recordScan(apple);
      await open(store, backend).start();
      if (fetched) await open(store, backend).start();
      final before = backend.state.history.length;
      final revs = {
        for (final p in [apple, pear])
          p.name: backend.table.rows['scan:${p.barcode}']!.rev
      };
      // One of the two scans on this device can't be read.
      final raw = jsonDecode(prefs.getString('scan_history_v1')!) as List;
      (raw.first as Map)['scanned_at'] = null;
      await prefs.setString('scan_history_v1', jsonEncode(raw));
      final reopened = BasketStore(prefs);
      final account = open(reopened, backend);
      await account.start();
      print('scans in account before: $before; after the app opens: '
          '${backend.state.history.length}; on device: '
          '${reopened.history.length}; status: ${account.status}');
      expect(backend.state.history, isNotEmpty);
      // Apple's scan is the unreadable one. Both rows stay as they were.
      expect(reopened.history.map((r) => r.product.name),
          fetched ? ['Pear'] : ['Apple', 'Pear']);
      for (final p in [apple, pear]) {
        final row = backend.table.rows['scan:${p.barcode}']!;
        expect(row.value, isNotNull, reason: p.name);
        expect(row.rev, revs[p.name], reason: p.name);
      }
    });
  }

  // ---- Added with sync v2 --------------------------------------------------

  for (final removedFirst in [true, false]) {
    test(
        'removal-wins-over-unsynced-quantity (removal sent first: '
        '$removedFirst)', () async {
      final backend = NetBackend();
      final storeA = await freshStore();
      await open(storeA, backend).verifyCode(mail, code);
      await storeA.add(apple);
      await pumpEventQueue();
      final storeB = await freshStore();
      await open(storeB, backend).verifyCode(mail, code);
      backend.offline = true;
      await storeA.remove(apple.barcode);
      await storeB.setQuantity(apple, 4);
      await pumpEventQueue();
      backend.offline = false;
      for (final s in removedFirst ? [storeA, storeB] : [storeB, storeA]) {
        await open(s, backend).start();
      }
      // Both open the app again later.
      await open(storeA, backend).start();
      await open(storeB, backend).start();
      print('basket on A: ${names(storeA.basket)}, on B: '
          '${names(storeB.basket)}, in account: '
          '${names(backend.state.basket)}');
      expect(backend.state.basket, isEmpty);
      expect(storeA.basket, isEmpty);
      expect(storeB.basket, isEmpty);
    });
  }

  test('same-product-higher-quantity-wins', () async {
    final backend = NetBackend();
    final storeA = await freshStore();
    await open(storeA, backend).verifyCode(mail, code);
    await storeA.add(apple);
    await pumpEventQueue();
    final storeB = await freshStore();
    await open(storeB, backend).verifyCode(mail, code);
    backend.offline = true;
    await storeA.setQuantity(apple, 5);
    await storeB.setQuantity(apple, 3);
    await pumpEventQueue();
    backend.offline = false;
    await open(storeA, backend).start();
    await open(storeB, backend).start();
    await open(storeA, backend).start();
    expect(backend.state.basket.single.quantity, 5);
    expect(storeA.basket.single.quantity, 5);
    expect(storeB.basket.single.quantity, 5);
  });

  test('retries-by-itself-without-a-change', () async {
    AccountService.retryDelay = const Duration(milliseconds: 50);
    addTearDown(() => AccountService.retryDelay = const Duration(seconds: 2));
    final store = await freshStore();
    final backend = NetBackend()
      ..carts['old'] = cart('old', DateTime(2026, 11, 1));
    backend.offline = true;
    final account = open(store, backend);
    backend.email = mail;
    await account.start();
    final before = account.status;
    backend.offline = false;
    await Future<void>.delayed(const Duration(milliseconds: 500));
    print('status after the failed start: $before; later: ${account.status}');
    expect(before, SyncStatus.failed);
    expect(account.status, SyncStatus.synced);
    expect(store.savedCarts, hasLength(1));
  });

  String figures(ChoiceStats s) => [
        for (final b in [s.thisMonth, s.thisYear, s.allTime])
          '${b.byGrade.values.toList()} not rated ${b.notRated}'
      ].join(' | ');

  test('past-years-folded-on-a-device-without-account', () async {
    final store = await freshStore();
    final prefs = await SharedPreferences.getInstance();
    await store.add(apple);
    await store.saveCart(now: DateTime(2025, 3, 1));
    await store.setQuantity(pear, 2);
    await store.saveCart(now: DateTime(2025, 12, 31, 23));
    await store.add(apple);
    await store.saveCart(now: DateTime(2026, 1, 2));
    await store.recordScan(pear, now: DateTime(2025, 6, 1));
    await store.recordScan(apple, now: DateTime(2026, 1, 2));
    final now = DateTime(2026, 1, 3);
    final before = figures(store.choiceStats(now: now));
    await store.archivePastYears(now: now);
    final after = figures(store.choiceStats(now: now));
    final reloaded = figures(BasketStore(prefs).choiceStats(now: now));
    print('figures before: $before\nafter: $after\nafter a reload: $reloaded');
    expect(after, before);
    expect(reloaded, before);
    expect([for (final c in store.savedCarts) c.savedAt.year], [2026]);
    expect([for (final r in store.history) r.product.name], ['Apple']);
  });

  test('past-years-folded-in-the-account', () async {
    final backend = NetBackend();
    final store = await freshStore();
    await open(store, backend).verifyCode(mail, code);
    await store.add(apple);
    await store.saveCart(now: DateTime(2025, 12, 1));
    await store.setQuantity(pear, 3);
    await store.saveCart(now: DateTime(2026, 1, 2));
    await store.recordScan(pear, now: DateTime(2025, 6, 1));
    await pumpEventQueue();
    final now = DateTime(2026, 1, 3);
    final before = figures(store.choiceStats(now: now));
    // Early in 2026 the app opens again.
    backend.table.thisYear = 2026;
    await (open(store, backend)..now = () => now).start();
    final after = figures(store.choiceStats(now: now));
    // A second device signs in later.
    final other = await freshStore();
    await (open(other, backend)..now = () => now).verifyCode(mail, code);
    print('figures before: $before\nafter: $after\n'
        'on a new device: ${figures(other.choiceStats(now: now))}');
    expect(after, before);
    expect(figures(other.choiceStats(now: now)), before);
    expect([for (final c in store.savedCarts) c.savedAt.year], [2026]);
    expect([for (final c in backend.carts.values) c.savedAt.year], [2026]);
    expect(store.history, isEmpty);
    expect(backend.state.history, isEmpty);
  });

  test('past-year-cart-saved-offline-reaches-the-account-later', () async {
    final backend = NetBackend()..table.thisYear = 2026;
    final store = await freshStore();
    final now = DateTime(2026, 1, 5);
    final account = open(store, backend)..now = () => now;
    await account.verifyCode(mail, code);
    backend.offline = true;
    await store.add(apple);
    await store.saveCart(now: DateTime(2025, 12, 31, 22));
    await pumpEventQueue();
    final before = figures(store.choiceStats(now: now));
    backend.offline = false;
    await account.retry();
    print('figures before: $before\n'
        'after: ${figures(store.choiceStats(now: now))}');
    expect(figures(store.choiceStats(now: now)), before);
    expect(store.savedCarts, isEmpty);
    expect(backend.carts, isEmpty);
  });

  test('past-year-folded-although-the-first-visit-is-early', () async {
    final backend = NetBackend()..table.thisYear = 2026;
    final store = await freshStore();
    await (open(store, backend)..now = () => DateTime(2026, 12, 22))
        .verifyCode(mail, code);
    await store.add(apple);
    await store.saveCart(now: DateTime(2026, 3, 1));
    await store.recordScan(pear, now: DateTime(2026, 5, 1));
    await pumpEventQueue();
    final before = figures(store.choiceStats(now: DateTime(2027, 1, 2)));
    // 1 January 2027, 09:00 in Vienna: the server's year is still 2026.
    await (open(store, backend)..now = () => DateTime(2027, 1, 1, 9)).start();
    final early = backend.carts.length;
    // From 12:00 UTC the server folds 2026. Visits without a change.
    backend.table.thisYear = 2027;
    await (open(store, backend)..now = () => DateTime(2027, 1, 1, 14)).start();
    final after = figures(store.choiceStats(now: DateTime(2027, 1, 2)));
    final pushes = backend.pushes;
    for (final day in [2, 10, 31]) {
      await (open(store, backend)..now = () => DateTime(2027, 1, day)).start();
    }
    print('carts in account at 09:00: $early; after 14:00: '
        '${backend.carts.length}; on device: ${store.savedCarts.length}; '
        'scans in account: ${backend.state.history.length}; asks after '
        'the fold: ${backend.pushes - pushes}\n'
        'figures before: $before\nafter: $after');
    expect(early, 1);
    expect(backend.carts, isEmpty, reason: '2026 carts removed on 1 January');
    expect(backend.state.history, isEmpty, reason: '2026 scans removed');
    expect(store.savedCarts, isEmpty);
    expect(after, before);
    expect(backend.pushes, pushes, reason: 'nothing left to fold, no request');
  });

  test('two-saves-inside-one-round-trip', () async {
    final backend = NetBackend();
    final storeA = await freshStore();
    final accountA = open(storeA, backend);
    await accountA.verifyCode(mail, code);
    await storeA.add(apple);
    await storeA.add(pear);
    await pumpEventQueue();
    final storeB = await freshStore();
    final accountB = open(storeB, backend);
    await accountB.verifyCode(mail, code);
    // B sends Apple 2 and removes Pear; its request waits on the way.
    backend.holdPush = Completer<void>();
    await storeB.setQuantity(apple, 2);
    await storeB.remove(pear.barcode);
    await pumpEventQueue();
    // Meanwhile A's request, Apple 3 and Pear 4, is stored first.
    final held = backend.holdPush!;
    backend.holdPush = null;
    await storeA.setQuantity(apple, 3);
    await storeA.setQuantity(pear, 4);
    await pumpEventQueue();
    final first = backend.state.basket;
    held.complete();
    await pumpEventQueue();
    await accountA.retry();
    await accountB.retry();
    String basket(List<BasketItem> b) =>
        [for (final i in b) '${i.product.name} ${i.quantity}'].join(', ');
    print('account after A: ${basket(first)}; after B: '
        '${basket(backend.state.basket)}; A: ${basket(storeA.basket)}; '
        'B: ${basket(storeB.basket)}');
    expect(basket(first), 'Apple 3, Pear 4');
    expect(basket(backend.state.basket), 'Apple 3');
    expect(basket(storeA.basket), 'Apple 3');
    expect(basket(storeB.basket), 'Apple 3');
  });

  // ---- Two devices, clearing, and unreadable entries -----------------------

  List<String> scans(Iterable<ScanRecord> records) =>
      [for (final r in records) r.product.name]..sort();

  List<String> ids(Iterable<SavedCart> carts) =>
      [for (final c in carts) c.id]..sort();

  /// The keys of the account's rows of [kind] that aren't deleted.
  List<String> live(NetBackend backend, SyncKind kind) => [
        for (final e in backend.table.rows.values)
          if (e.kind == kind && e.value != null) e.key
      ]..sort();

  for (final offline in [false, true]) {
    test(
        'two-devices-merge-scans-country-and-carts '
        '(${offline ? 'offline' : 'online'})', () async {
      final backend = NetBackend();
      final storeA = await freshStore();
      await open(storeA, backend).verifyCode(mail, code);
      final storeB = await freshStore();
      await open(storeB, backend).verifyCode(mail, code);

      backend.offline = offline;
      await storeA.recordScan(apple);
      await storeB.recordScan(pear);
      await storeA.setCountry(Country.byCode('DE')!);
      await storeA.add(apple);
      final onA = await storeA.saveCart(now: DateTime(2026, 12, 1));
      await storeB.add(pear);
      final onB = await storeB.saveCart(now: DateTime(2026, 12, 2));
      await pumpEventQueue();
      backend.offline = false;
      await open(storeA, backend).start();
      await open(storeB, backend).start();
      await open(storeA, backend).start();

      final both = [onA!.id, onB!.id]..sort();
      expect(scans(backend.state.history), ['Apple', 'Pear']);
      expect(backend.state.country, 'DE');
      expect(ids(backend.carts.values), both);
      for (final s in [storeA, storeB]) {
        expect(scans(s.history), ['Apple', 'Pear']);
        expect(s.country.code, 'DE');
        expect(s.countryChosen, isTrue);
        expect(ids(s.savedCarts), both);
        expect(s.hasUnsavedChanges, isFalse);
      }
    });
  }

  test('two-devices-change-the-country', () async {
    final backend = NetBackend();
    final storeA = await freshStore();
    await open(storeA, backend).verifyCode(mail, code);
    final storeB = await freshStore();
    await open(storeB, backend).verifyCode(mail, code);
    backend.offline = true;
    await storeA.setCountry(Country.byCode('DE')!);
    await storeB.setCountry(Country.byCode('CH')!);
    await pumpEventQueue();
    backend.offline = false;
    // B reaches the account last.
    await open(storeA, backend).start();
    await open(storeB, backend).start();
    await open(storeA, backend).start();
    expect(backend.state.country, 'CH');
    expect(storeA.country.code, 'CH');
    expect(storeB.country.code, 'CH');
  });

  for (final offline in [false, true]) {
    test(
        'clear-my-data-reaches-account-and-other-device '
        '(cleared ${offline ? 'offline' : 'online'})', () async {
      final backend = NetBackend();
      backend.table.write(SyncKind.year, '2025', {
        'grades': {'a': 2}
      });
      final storeA = await freshStore();
      final prefsA = await SharedPreferences.getInstance();
      await open(storeA, backend).verifyCode(mail, code);
      await storeA.add(apple);
      await storeA.saveCart();
      await storeA.add(pear);
      await storeA.recordScan(apple);
      await storeA.setCountry(Country.byCode('DE')!);
      await pumpEventQueue();
      final storeB = await freshStore();
      await open(storeB, backend).verifyCode(mail, code);
      for (final kind in SyncKind.values) {
        expect(live(backend, kind), isNotEmpty, reason: '$kind before');
      }
      expect(storeB.savedCarts, hasLength(1));

      backend.offline = offline;
      await storeA.clearAll();
      await pumpEventQueue();
      // Offline, the app is closed and opened again before it can send.
      final reopened = offline ? BasketStore(prefsA) : storeA;
      _open.remove(storeA)!.dispose();
      backend.offline = false;
      await open(reopened, backend).start();
      await pumpEventQueue();
      await open(storeB, backend).start();

      for (final kind in SyncKind.values) {
        expect(live(backend, kind), isEmpty, reason: '$kind in the account');
      }
      for (final s in [reopened, storeB]) {
        expect(s.basket, isEmpty);
        expect(s.history, isEmpty);
        expect(s.savedCarts, isEmpty);
        expect(s.yearTotals, isEmpty);
        expect(s.countryChosen, isFalse);
        expect(s.hasUnsavedChanges, isFalse);
      }
    });
  }

  test('unreadable-rows-in-the-account-stay-and-the-rest-syncs', () async {
    final backend = NetBackend();
    final noName = {
      'product': {'barcode': '9'},
      'quantity': 1,
    };
    final noDate = {'product': pear.toJson()..['barcode'] = '8'};
    backend.table
      ..write(SyncKind.basket, '9', noName)
      ..write(SyncKind.scan, '8', noDate)
      ..write(SyncKind.basket, pear.barcode,
          const BasketItem(product: pear).toJson())
      ..write(SyncKind.scan, pear.barcode,
          ScanRecord(product: pear, scannedAt: DateTime(2026, 12, 1)).toJson());
    final store = await freshStore();
    final account = open(store, backend);
    await account.verifyCode(mail, code);
    expect(account.status, SyncStatus.synced);
    expect(names(store.basket), ['Pear']);
    expect(scans(store.history), ['Pear']);

    await store.add(apple);
    await store.recordScan(apple);
    await pumpEventQueue();
    await open(store, backend).start();

    expect(account.status, SyncStatus.synced);
    expect(store.hasUnsavedChanges, isFalse);
    expect(live(backend, SyncKind.basket), ['1', '2', '9']);
    expect(live(backend, SyncKind.scan), ['1', '2', '8']);
    expect(backend.table.rows['basket:9']!.value, noName);
    expect(backend.table.rows['scan:8']!.value, noDate);
  });

  /// Spoils the stored entry of [key] that [test] picks.
  Future<void> spoil(SharedPreferences prefs, String key,
      void Function(Map<String, dynamic>) change) async {
    final raw = jsonDecode(prefs.getString(key)!) as List;
    change(raw.first as Map<String, dynamic>);
    await prefs.setString(key, jsonEncode(raw));
  }

  test('unreadable-cart-on-the-device-keeps-its-account-row', () async {
    final backend = NetBackend()
      ..carts['a'] = cart('a', DateTime(2026, 11, 2))
      ..carts['b'] = cart('b', DateTime(2026, 11, 1));
    final store = await freshStore();
    final prefs = await SharedPreferences.getInstance();
    await open(store, backend).verifyCode(mail, code);
    final row = backend.table.rows['cart:a']!;
    await spoil(prefs, 'saved_carts_v1', (c) => c['saved_at'] = null);

    final reopened = BasketStore(prefs);
    expect(ids(reopened.savedCarts), ['b']);
    final account = open(reopened, backend);
    await account.start();
    await reopened.add(pear);
    await reopened.saveCart(now: DateTime(2026, 12, 1));
    await pumpEventQueue();

    expect(account.status, SyncStatus.synced);
    expect(backend.carts.keys, hasLength(3));
    expect(backend.table.rows['cart:a'], same(row));
  });

  test('unreadable-basket-item-with-an-unsent-change-keeps-its-account-row',
      () async {
    final backend = NetBackend();
    final store = await freshStore();
    final prefs = await SharedPreferences.getInstance();
    await open(store, backend).verifyCode(mail, code);
    await store.add(apple);
    await pumpEventQueue();
    backend.offline = true;
    await store.setQuantity(apple, 2);
    await pumpEventQueue();
    await spoil(prefs, 'basket_v1', (i) => i['quantity'] = 'two');
    backend.offline = false;

    final account = open(BasketStore(prefs), backend);
    await account.start();

    expect(account.status, SyncStatus.synced);
    expect(live(backend, SyncKind.basket), ['1']);
  });

  group('the move from the old app', () {
    Map<String, dynamic> item(Product p, int n) =>
        BasketItem(product: p, quantity: n).toJson();

    /// A device that synced with the old app version: its basket is Apple
    /// and Pear, saved to the account (user_state) by the old app.
    Future<BasketStore> oldDevice() async {
      SharedPreferences.setMockInitialValues({
        'basket_v1': jsonEncode([item(apple, 2), item(pear, 1)]),
        'state_changed_at_v1': '2026-12-22T10:00:00.000Z',
        'state_saved_at_v1': '2026-12-22T10:00:00.000Z',
        'synced_cart_ids_v1': <String>[],
        'account_owner_v1': mail,
      });
      SharedPreferences.resetStatic();
      return BasketStore(await SharedPreferences.getInstance());
    }

    test('old-app-save-between-script-and-publish', () async {
      final backend = NetBackend()..email = mail;
      // The script runs while the account has Apple.
      backend.table
        ..oldBasket = [item(apple, 2)]
        ..copyOldTables();
      // Before the publish, the old app adds Pear and saves.
      backend.table
          .oldAppWrite(basket: [item(apple, 2), item(pear, 1)], history: []);
      // After the publish, the device opens the new version.
      final store = await oldDevice();
      await open(store, backend).start();
      print('device: ${names(store.basket)}; account: '
          '${names(backend.state.basket)}');
      expect(names(store.basket), ['Apple', 'Pear']);
      expect(names(backend.state.basket), ['Apple', 'Pear']);
    });

    test('old-tab-after-publish-keeps-newer-changes', () async {
      final backend = NetBackend()..email = mail;
      backend.table
        ..oldBasket = [item(apple, 2)]
        ..copyOldTables();
      final store = await freshStore();
      await open(store, backend).verifyCode(mail, code);
      // The new version lowers Apple to 1.
      await store.setQuantity(apple, 1);
      await pumpEventQueue();
      // An old tab, never reloaded, saves its stale copy with Pear added.
      backend.table
          .oldAppWrite(basket: [item(apple, 2), item(pear, 1)], history: []);
      await open(store, backend).start();
      String basket(List<BasketItem> b) =>
          [for (final i in b) '${i.product.name} ${i.quantity}'].join(', ');
      print('account: ${basket(backend.state.basket)}; device: '
          '${basket(store.basket)}');
      expect(basket(backend.state.basket), 'Apple 1, Pear 1');
      expect(basket(store.basket), 'Apple 1, Pear 1');
    });

    test('script-run-again-after-publish', () async {
      final backend = NetBackend()..email = mail;
      backend.table
        ..oldBasket = [item(apple, 2), item(pear, 1)]
        ..copyOldTables();
      final store = await oldDevice();
      await open(store, backend).start();
      await store.remove(apple.barcode);
      await pumpEventQueue();
      // The script runs a second time.
      backend.table.copyOldTables();
      await open(store, backend).start();
      print('device: ${names(store.basket)}; account: '
          '${names(backend.state.basket)}');
      expect(names(store.basket), ['Pear']);
      expect(names(backend.state.basket), ['Pear']);
    });
  });

  group('data in today\'s format', () {
    final c1 = cart('c1', DateTime(2026, 11, 1));
    final c2 = cart('c2', DateTime(2026, 11, 2));
    final c3 = cart('c3', DateTime(2026, 11, 3));
    final c4 = cart('c4', DateTime(2026, 11, 4));
    final scan = ScanRecord(product: pear, scannedAt: DateTime(2026, 12, 1));

    /// A device that synced with today's app version, then saved c3 and
    /// deleted c2 without a connection.
    Future<(BasketStore, SharedPreferences)> device(
        {required bool basketSaved, int apples = 2}) async {
      SharedPreferences.setMockInitialValues({
        'basket_v1':
            jsonEncode([BasketItem(product: apple, quantity: apples).toJson()]),
        'saved_carts_v1': jsonEncode([c3.toJson(), c1.toJson()]),
        'scan_history_v1': jsonEncode([scan.toJson()]),
        'country_v1': 'DE',
        'state_changed_at_v1':
            basketSaved ? '2026-12-01T10:00:00.000Z' : '2026-12-02T09:00:00Z',
        'state_saved_at_v1': '2026-12-01T10:00:00.000Z',
        'synced_cart_ids_v1': ['c1', 'c2'],
        'account_owner_v1': mail,
      });
      SharedPreferences.resetStatic();
      final prefs = await SharedPreferences.getInstance();
      return (BasketStore(prefs), prefs);
    }

    /// The account as the one-time copy in supabase/sync-v2.sql leaves it,
    /// after another device added c4.
    NetBackend account({List<BasketItem>? basket}) {
      final backend = NetBackend()
        ..email = mail
        ..state = CloudData(
            basket: basket ?? const [BasketItem(product: apple, quantity: 2)],
            history: [scan],
            country: 'DE');
      backend.carts
        ..['c1'] = c1
        ..['c2'] = c2
        ..['c4'] = c4;
      return backend;
    }

    test('carries over a device that was saved', () async {
      final (store, prefs) = await device(basketSaved: true);
      final backend = account();
      await open(store, backend).start();
      print('carts on the device: ${store.savedCarts.map((c) => c.id)}, in '
          'the account: ${backend.carts.keys}');
      expect({for (final c in store.savedCarts) c.id}, {'c1', 'c3', 'c4'});
      expect(backend.carts.keys.toSet(), {'c1', 'c3', 'c4'});
      expect(store.basket.single.quantity, 2);
      expect(store.history.single.product.name, 'Pear');
      expect(store.country.code, 'DE');
      expect(store.hasUnsavedChanges, isFalse);
      expect(prefs.getStringList('synced_cart_ids_v1'), isNull);
    });

    for (final (what, change) in <(String, void Function(Map))>[
      ('its date is unreadable', (c) => c['saved_at'] = null),
      ('its id is unreadable', (c) => c['id'] = null),
    ]) {
      test('an unreadable cart on the device keeps its account row: $what',
          () async {
        final (_, prefs) = await device(basketSaved: true);
        final raw = jsonDecode(prefs.getString('saved_carts_v1')!) as List;
        change(raw.last as Map); // c1, which the account has
        await prefs.setString('saved_carts_v1', jsonEncode(raw));
        final backend = account();
        final store = BasketStore(prefs);
        backend.offline = true;
        await open(store, backend).start();
        // A change rewrites the stored carts before the first sync.
        await store.deleteSavedCart('c3');
        backend.offline = false;
        await open(BasketStore(prefs), backend).start();
        expect(backend.carts.keys, containsAll(['c1', 'c4']));
      });
    }

    test('an unreadable cart list on the device deletes nothing', () async {
      final (_, prefs) = await device(basketSaved: true);
      await prefs.setString('saved_carts_v1', 'not json');
      final backend = account();
      final store = BasketStore(prefs);
      await open(store, backend).start();
      expect(backend.carts.keys.toSet(), {'c1', 'c2', 'c4'});
      expect(ids(store.savedCarts), ['c1', 'c2', 'c4']);
    });

    test('carries over unsaved basket changes', () async {
      final (store, _) = await device(basketSaved: false, apples: 3);
      final backend = account(basket: const [
        BasketItem(product: apple, quantity: 2),
        BasketItem(product: pear),
      ]);
      await open(store, backend).start();
      String basket(List<BasketItem> b) =>
          [for (final i in b) '${i.product.name} ${i.quantity}'].join(', ');
      print('basket on the device: ${basket(store.basket)}, in the account: '
          '${basket(backend.state.basket)}');
      expect(basket(store.basket), 'Apple 3, Pear 1');
      expect(basket(backend.state.basket), 'Apple 3, Pear 1');
      expect(backend.carts.keys.toSet(), {'c1', 'c3', 'c4'});
    });
  });

  // ---- Review round 1 ------------------------------------------------------

  List<String> scanTimes(Iterable<ScanRecord> records) =>
      [for (final r in records) '${r.product.name} ${r.scannedAt}'];

  test('scan-offline-after-new-year-survives-the-fold', () async {
    final backend = NetBackend()..table.thisYear = 2026;
    final store = await freshStore();
    await (open(store, backend)..now = () => DateTime(2026, 12, 22))
        .verifyCode(mail, code);
    await store.add(apple);
    await store.saveCart(now: DateTime(2026, 3, 1));
    await store.recordScan(pear, now: DateTime(2026, 5, 1));
    await pumpEventQueue();
    backend.table.thisYear = 2027;
    backend.offline = true;
    final now = DateTime(2027, 1, 2, 10);
    final account = open(store, backend)..now = () => now;
    await account.start();
    await store.recordScan(pear, now: now);
    backend.offline = false;
    await account.retry();
    expect(scanTimes(store.history), ['Pear $now']);
    expect(scanTimes(backend.state.history), ['Pear $now']);
  });

  for (final pullsFirst in [false, true]) {
    test(
        'scan-on-second-device-after-the-fold-survives '
        '(${pullsFirst ? 'after a fetch' : 'before any fetch'})', () async {
      final backend = NetBackend()..table.thisYear = 2026;
      final storeA = await freshStore();
      await (open(storeA, backend)..now = () => DateTime(2026, 12, 22))
          .verifyCode(mail, code);
      await storeA.recordScan(pear, now: DateTime(2026, 5, 1));
      await pumpEventQueue();
      final storeB = await freshStore();
      final b = open(storeB, backend)..now = () => DateTime(2026, 12, 22);
      await b.verifyCode(mail, code);
      backend.table.thisYear = 2027;
      final now = DateTime(2027, 1, 2, 10);
      await (open(storeA, backend)..now = () => now).start();
      backend.offline = pullsFirst;
      await storeB.recordScan(pear, now: now);
      await pumpEventQueue();
      backend.offline = false;
      if (pullsFirst) await b.retry();
      await pumpEventQueue();
      expect(scanTimes(storeB.history), ['Pear $now']);
      expect(scanTimes(backend.state.history), ['Pear $now']);
    });
  }

  /// A signed-in device whose push answers can be lost. The automatic retry
  /// comes later than the person's next tap.
  Future<(LostReplyBackend, BasketStore, AccountService)> lossy() async {
    AccountService.retryDelay = const Duration(minutes: 5);
    addTearDown(() => AccountService.retryDelay = const Duration(seconds: 2));
    final backend = LostReplyBackend();
    final store = await freshStore();
    final account = open(store, backend);
    await account.verifyCode(mail, code);
    await store.add(apple);
    await pumpEventQueue();
    return (backend, store, account);
  }

  test('re-added-item-stays-after-lost-reply', () async {
    final (backend, store, _) = await lossy();
    backend.lose = true;
    await store.remove(apple.barcode);
    await pumpEventQueue();
    backend.lose = false;
    await store.add(apple);
    await pumpEventQueue();
    expect(names(store.basket), ['Apple']);
    expect(names(backend.state.basket), ['Apple']);
  });

  test('lowered-quantity-stays-after-lost-reply', () async {
    final (backend, store, _) = await lossy();
    backend.lose = true;
    await store.setQuantity(apple, 5);
    await pumpEventQueue();
    backend.lose = false;
    await store.setQuantity(apple, 2);
    await pumpEventQueue();
    expect(store.basket.single.quantity, 2);
    expect(backend.state.basket.single.quantity, 2);
  });

  test('re-added-item-stays-after-tab-closed-mid-push', () async {
    final (backend, store, _) = await lossy();
    backend.lose = true;
    await store.remove(apple.barcode);
    await pumpEventQueue();
    backend.lose = false;
    backend.offline = true;
    await store.add(apple);
    await pumpEventQueue();
    backend.offline = false;
    await open(store, backend).start();
    await pumpEventQueue();
    expect(names(store.basket), ['Apple']);
    expect(names(backend.state.basket), ['Apple']);
  });

  for (final otherFoldsFirst in [false, true]) {
    test(
        'cart-deleted-offline-stays-out-of-the-year-total '
        '(${otherFoldsFirst ? 'another device folds first' : 'one device'})',
        () async {
      final backend = NetBackend()..table.thisYear = 2026;
      final store = await freshStore();
      final account = open(store, backend)..now = () => DateTime(2026, 12, 22);
      await account.verifyCode(mail, code);
      await store.add(apple);
      await store.saveCart(now: DateTime(2026, 3, 1));
      await store.setQuantity(pear, 4);
      await store.saveCart(now: DateTime(2026, 6, 1));
      await pumpEventQueue();
      backend.offline = true;
      final pearCart = store.savedCarts
          .firstWhere((c) => c.items.single.product.barcode == pear.barcode);
      await store.deleteSavedCart(pearCart.id);
      await pumpEventQueue();
      final now = DateTime(2027, 1, 2);
      final before = figures(store.choiceStats(now: now));
      backend.offline = false;
      backend.table.thisYear = 2027;
      if (otherFoldsFirst) backend.table.push(const []);
      await (open(store, backend)..now = () => now).start();
      await pumpEventQueue();
      expect(figures(store.choiceStats(now: now)), before);
      expect(backend.table.rows['year:2026']?.value, {
        'grades': {'a': 1}
      });
    });
  }

  for (final lostAnswer in [false, true]) {
    test(
        'late-clear-keeps-a-cart-saved-later-elsewhere '
        '(${lostAnswer ? 'lost answer' : 'offline'})', () async {
      final (backend, storeA, a) = await lossy();
      await storeA.saveCart();
      await pumpEventQueue();
      backend.lose = lostAnswer;
      backend.offline = !lostAnswer;
      await a.clearData();
      await pumpEventQueue();
      backend.lose = false;
      backend.offline = false;
      final storeB = await freshStore();
      await open(storeB, backend).verifyCode(mail, code);
      await storeB.add(pear);
      await storeB.saveCart();
      await pumpEventQueue();
      await a.retry();
      await open(storeB, backend).start();
      expect(storeB.savedCarts, hasLength(1));
      expect(backend.carts, hasLength(1));
      expect(storeA.savedCarts.single.id, storeB.savedCarts.single.id);
    });
  }

  test('clear-removes-a-cart-this-device-has-not-fetched', () async {
    final (backend, storeA, a) = await lossy();
    final storeB = await freshStore();
    await open(storeB, backend).verifyCode(mail, code);
    await storeB.saveCart();
    await pumpEventQueue();
    expect(backend.carts, hasLength(1));
    await a.clearData();
    await pumpEventQueue();
    expect(backend.carts, isEmpty);
    expect(storeA.savedCarts, isEmpty);
  });
}
