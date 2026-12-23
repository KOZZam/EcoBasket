// Account sync with the real SupabaseBackend. A MockClient stands in for
// PostgREST, with the sync_entries table and sync_push function of
// supabase/sync-v2.sql (see sync_table.dart), so nothing leaves this
// computer. The tests are the proofs of
// .factory/sync-fixes/repro/problem/server_test.dart, adapted to the row
// interface; each keeps its scenario and its expectation.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:ecobasket/models/basket.dart';
import 'package:ecobasket/models/product.dart';
import 'package:ecobasket/services/account_service.dart';
import 'package:ecobasket/services/basket_store.dart';
import 'package:ecobasket/services/supabase_backend.dart';
import 'package:ecobasket/services/sync_rules.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
// Comes with shared_preferences; only the in-memory store is used.
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'account_test.dart' show apple, freshStore, pear;
import 'sync_table.dart';

/// PostgREST and the sign-in server, as far as the app uses them.
class Server {
  bool offline = false;
  int maxRows = 1000;

  /// Each person's sync_entries rows.
  final tables = <String, SyncTable>{};
  final log = <({String what, int bytes, int url, String body})>[];

  SyncTable table(String user) => tables.putIfAbsent(user, SyncTable.new);

  static String _token(String user) {
    String part(Object o) =>
        base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
    return '${part({'alg': 'HS256', 'typ': 'JWT'})}.'
        '${part({'sub': user, 'exp': 4102444800})}.c2ln';
  }

  static Map<String, dynamic> _row(SyncEntry e) => {
        'kind': e.kind.name,
        'key': e.key,
        'value': e.value,
        'rev': e.rev,
        'writer': e.writer,
        'folded': e.folded ? <String, dynamic>{} : null,
      };

  Future<http.Response> handle(http.Request r) async {
    if (offline) throw http.ClientException('offline', r.url);
    http.Response json(Object body) =>
        http.Response.bytes(utf8.encode(jsonEncode(body)), 200,
            headers: {'content-type': 'application/json'}, request: r);
    final path = r.url.path;
    if (path.endsWith('/verify')) {
      final user = (jsonDecode(r.body) as Map)['email'] as String;
      return json({
        'access_token': _token(user),
        'token_type': 'bearer',
        'expires_in': 3600,
        'refresh_token': 'r',
        'user': {
          'id': user,
          'email': user,
          'aud': 'authenticated',
          'app_metadata': <String, dynamic>{},
          'user_metadata': <String, dynamic>{},
          'created_at': '2026-12-01T00:00:00Z',
        },
      });
    }
    if (path.endsWith('/logout')) return http.Response('', 204, request: r);
    final jwt = r.headers['Authorization']!.split('.')[1];
    final user =
        (jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(jwt))))
            as Map)['sub'];
    final mine = table(user as String);
    final name = path.split('/').last;
    late http.Response answer;
    if (r.method == 'GET' && name == 'sync_entries') {
      final q = r.url.queryParameters;
      final since = int.parse(q['rev']!.substring('gt.'.length));
      final limit = int.parse(q['limit'] ?? '$maxRows');
      expect(q['order'], startsWith('rev.asc'));
      answer = json(
          [for (final e in mine.since(since, min(limit, maxRows))) _row(e)]);
    } else if (r.method == 'POST' && name == 'sync_clear') {
      final p = jsonDecode(r.body) as Map;
      final scope = ClearScope(
          seen: p['seen'] as int,
          age: Duration(microseconds: ((p['age'] as num) * 1e6).round()),
          device: p['device'] as String);
      answer = json([for (final e in mine.clear(scope)) _row(e)]);
    } else if (r.method == 'POST' && name == 'sync_push') {
      final changes = [
        for (final c in (jsonDecode(r.body) as Map)['changes'] as List)
          SyncChange(
              SyncKind.values.byName((c as Map)['kind'] as String),
              c['key'] as String,
              c['value'] as Map<String, dynamic>?,
              c['base'] as int?,
              device: c['device'] as String?)
      ];
      answer = json([for (final e in mine.push(changes)) _row(e)]);
    } else {
      fail('The app asked for ${r.method} ${r.url}');
    }
    log.add((
      what: '${r.method} $name ${r.url.query.length > 60 ? '' : r.url.query}',
      bytes: r.method == 'GET' ? answer.bodyBytes.length : r.bodyBytes.length,
      url: r.url.toString().length,
      body: r.method == 'GET' ? '' : r.body,
    ));
    return answer;
  }
}

/// localStorage holds about 5 million characters per site.
class QuotaStore extends InMemorySharedPreferencesStore {
  QuotaStore({this.quota = 5 * 1024 * 1024}) : super.empty();

  /// Bytes the browser gives the site; a test can lower it to fill it.
  int quota;

  final _sizes = <String, int>{};

  /// Bytes in use.
  int get used => _sizes.values.fold(0, (a, b) => a + b);

  @override
  Future<bool> setValue(String type, String key, Object value) async {
    // shared_preferences_web stores jsonEncode(value).
    final size = key.length + jsonEncode(value).length;
    final others =
        _sizes.entries.fold(0, (n, e) => e.key == key ? n : n + e.value);
    if (others + size > quota) throw Exception('QuotaExceededError ($key)');
    _sizes[key] = size;
    return super.setValue(type, key, value);
  }
}

/// Products as Open Food Facts sends them, from mobile/test/fixtures.
List<Product> realProducts() => [
      for (final f in [
        'off_3017620422003',
        'off_4099200020136',
        'off_4099200029153',
        'off_9009700314135'
      ])
        Product.fromOpenFoodFacts(
            (jsonDecode(File('test/fixtures/$f.json').readAsStringSync())
                as Map<String, dynamic>)['product'] as Map<String, dynamic>,
            barcode: f)!
    ];

/// [p] under another barcode, so a basket can hold many of them.
Product as(Product p, int i) =>
    Product.fromJson({...p.toJson(), 'barcode': '${4000000000000 + i}'});

/// Cart [i] of an account, as the app stores it.
Map<String, dynamic> row(int i) => {
      'id': '${1760000000000000 + i}',
      'saved_at': DateTime.utc(2024).add(Duration(days: i)).toIso8601String(),
      'shop_name': null,
      'items': [const BasketItem(product: apple).toJson()],
    };

/// The basket of [user]'s account, by product name.
List<String?> accountBasket(Server server, String user) => [
      for (final e in server.table(user).rows.values)
        if (e.kind == SyncKind.basket && e.value != null)
          (e.value!['product'] as Map)['name'] as String?
    ];

void main() {
  late Server server;
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'http://localhost:1',
      publishableKey: 'test',
      httpClient: MockClient((r) => server.handle(r)),
      authOptions: const FlutterAuthClientOptions(
          localStorage: EmptyLocalStorage(),
          detectSessionInUri: false,
          autoRefreshToken: false),
    );
  });
  setUp(() {
    server = Server();
    AccountService.pushDelay = Duration.zero;
  });

  Future<void> settle() async {
    for (var i = 0; i < 20; i++) {
      await pumpEventQueue();
    }
  }

  test('offline-signout-keeps-data-for-next-person', () async {
    final store = await freshStore();
    server.table('ben@x.at').write(SyncKind.basket, pear.barcode,
        const BasketItem(product: pear).toJson());
    final account = AccountService(store, SupabaseBackend());
    await account.verifyCode('anne@x.at', '123456');
    await store.add(apple);
    await settle();
    server.offline = true;
    Object? error;
    try {
      await account.signOut();
    } catch (e) {
      error = e;
    }
    print('signOut threw: ${error.runtimeType}; signed in: '
        '${account.signedIn}; Anne\'s basket on device: '
        '${[for (final i in store.basket) i.product.name]}');
    server.offline = false;
    await account.verifyCode('ben@x.at', '123456');
    await settle();
    print('Ben\'s account basket after he signs in: '
        '${accountBasket(server, 'ben@x.at')}');
    expect(store.basket.map((i) => i.product.name), ['Pear']);
  });

  test('one-bad-cart-blocks-sync', () async {
    final store = await freshStore();
    final carts = [for (var i = 0; i < 3; i++) row(i)];
    // One product of one cart has no name.
    ((carts[1]['items'] as List).first['product'] as Map).remove('name');
    for (final c in carts) {
      server.table('a@x.at').write(SyncKind.cart, c['id'] as String, c);
    }
    final badId = 'cart:${carts[1]['id']}';
    final badRev = server.table('a@x.at').rows[badId]!.rev;
    final badValue = jsonEncode(carts[1]);
    final account = AccountService(store, SupabaseBackend());
    await account.verifyCode('a@x.at', '123456');
    await store.add(apple);
    final saved = await store.saveCart();
    await settle();
    await account.retry();
    print('status: ${account.status}; good carts shown from the account: '
        '${store.savedCarts.length - 1} of 2; new cart in account: '
        '${server.table('a@x.at').rows['cart:${saved!.id}']?.value != null}');
    expect(store.savedCarts, hasLength(3));
    // The unreadable cart's row stays in the account as it was.
    final bad = server.table('a@x.at').rows[badId]!;
    expect(bad.rev, badRev);
    expect(jsonEncode(bad.value), badValue);
  });

  for (final offline in [false, true]) {
    test(
        'clear-my-data-removes-unreadable-account-rows '
        '(${offline ? 'offline, then online' : 'online'})', () async {
      final store = await freshStore();
      final prefs = await SharedPreferences.getInstance();
      final mine = server.table('a@x.at');
      // A scan and a cart this version can't read: their products have no
      // name. The device never records them.
      mine.write(SyncKind.scan, '9', {
        'product': {'barcode': '9'}
      });
      mine.write(SyncKind.cart, 'bad', {
        'id': 'bad',
        'saved_at': '2026-05-01T10:00:00',
        'items': [
          {
            'product': {'barcode': '9'}
          }
        ],
      });
      mine.write(SyncKind.basket, apple.barcode,
          const BasketItem(product: apple).toJson());
      final bens = server.table('ben@x.at')
        ..write(SyncKind.basket, pear.barcode,
            const BasketItem(product: pear).toJson());
      final bensRow = bens.rows.values.single;
      var account = AccountService(store, SupabaseBackend());
      await account.verifyCode('a@x.at', '123456');
      await settle();
      expect(store.history, isEmpty);
      expect(store.savedCarts, isEmpty);

      server.offline = offline;
      await account.clearData();
      await settle();
      expect(store.basket, isEmpty);
      var after = store;
      if (offline) {
        expect(account.status, SyncStatus.failed);
        expect(store.hasUnsavedChanges, isTrue);
        // Added after clearing, so it must survive the clearing later on.
        await store.add(pear);
        account.dispose();
        after = BasketStore(prefs);
        server.offline = false;
        account = AccountService(after, SupabaseBackend());
        await account.start();
        await settle();
      }

      expect(account.status, SyncStatus.synced);
      expect(after.hasUnsavedChanges, isFalse);
      expect([
        for (final e in mine.rows.values)
          if (e.value != null) e.id
      ], [
        if (offline) 'basket:${pear.barcode}'
      ]);
      expect(mine.rows, contains('scan:9'));
      expect(mine.rows, contains('cart:bad'));
      expect(after.basket.map((i) => i.product.name), [if (offline) 'Pear']);
      expect(bens.rows.values.single, same(bensRow));
      account.dispose();
    });
  }

  test('more-than-1000-carts', () async {
    final store = await freshStore();
    final account = AccountService(store, SupabaseBackend());
    server.maxRows = 100000;
    for (var i = 0; i < 1005; i++) {
      server
          .table('a@x.at')
          .write(SyncKind.cart, row(i)['id'] as String, row(i));
    }
    await account.verifyCode('a@x.at', '123456');
    final before = store.savedCarts.length;
    final newest = store.savedCarts.first.id;
    server.maxRows = 1000;
    server.log.clear();
    account.dispose();
    await AccountService(store, SupabaseBackend()).start();
    print(
        'requests: ${server.log.map((e) => e.what)}; carts on device before: $before, '
        'after the app opens: ${store.savedCarts.length}; newest cart still '
        'there: ${store.savedCarts.any((c) => c.id == newest)}; in account: '
        '${server.table('a@x.at').rows.length}');
    expect(store.savedCarts, hasLength(1005));

    // A new device signs in while the server sends 1000 rows at most.
    final other = await freshStore();
    await AccountService(other, SupabaseBackend())
        .verifyCode('a@x.at', '123456');
    print('carts on a new device: ${other.savedCarts.length}');
    expect(other.savedCarts, hasLength(1005));
  });

  test('bytes-for-a-small-change', () async {
    final store = await freshStore();
    final products = realProducts();
    print('bytes per product: '
        '${[
      for (final p in products) utf8.encode(jsonEncode(p.toJson())).length
    ]}');
    final account = AccountService(store, SupabaseBackend());
    for (var i = 0; i < 100; i++) {
      await store.recordScan(as(products[i % 4], i));
    }
    for (var i = 0; i < 20; i++) {
      await store.add(as(products[i % 4], i));
    }
    final old = await store.saveCart(now: DateTime(2026, 1, 1));
    await account.verifyCode('a@x.at', '123456');
    await settle();
    void show(String title) {
      print('$title: ${[for (final e in server.log) '${e.what}= ${e.bytes}']}');
      server.log.clear();
    }

    server.log.clear();
    account.dispose();
    await AccountService(store, SupabaseBackend()).start();
    await settle();
    final openLog = [...server.log];
    show('open the app, no change');
    await store.add(as(products[0], 0));
    await settle();
    final oneMoreLog = [...server.log];
    show('one more of one product');
    await store.deleteSavedCart(old!.id);
    await settle();
    final deleteLog = [...server.log];
    show('delete one cart');
    expect(openLog.where((e) => e.what.startsWith('POST')), isEmpty,
        reason: 'nothing changed');
    expect(
        deleteLog.where((e) =>
            e.body.contains('"kind":"basket"') ||
            e.body.contains('"kind":"scan"')),
        isEmpty,
        reason: 'the basket and scans did not change');
    final oneMore = oneMoreLog.where((e) => e.what.startsWith('POST'));
    expect(oneMore, hasLength(1));
    expect(oneMore.single.bytes, lessThan(5000),
        reason: 'one basket row, not the whole basket and history');
  });

  // A browser of 1 MB instead of 5 MB: the same scenario, filled about four
  // times faster. Saving each cart writes every cart again, so filling the
  // storage takes time that grows with the square of its size; the explicit
  // timeout keeps a slow, busy machine from failing the test.
  test('browser-storage-full', timeout: const Timeout(Duration(minutes: 3)),
      () async {
    final products = realProducts();
    final items = [
      for (var i = 0; i < 20; i++) BasketItem(product: as(products[i % 4], i))
    ];
    SharedPreferences.resetStatic();
    SharedPreferencesStorePlatform.instance = QuotaStore(quota: 1024 * 1024);
    final store = await BasketStore.load();
    var saved = 0;
    Object? error;
    while (error == null && saved < 1000) {
      for (final i in items) {
        await store.setQuantity(i.product, 1);
      }
      try {
        await store.saveCart(now: DateTime(2024).add(Duration(days: saved)));
        saved++;
      } catch (e) {
        error = e;
      }
    }
    SharedPreferences.resetStatic();
    final again = await BasketStore.load();
    print('carts of 20 products saved before the failure: $saved; error: '
        '$error; carts in memory: ${store.savedCarts.length}; after a '
        'reload: ${again.savedCarts.length}');

    expect(error, isA<StorageFull>(), reason: 'the person is told');
    expect(store.savedCarts, hasLength(saved));
    expect(again.savedCarts, hasLength(saved), reason: 'no saved cart lost');

    // The same number of carts in an account, on an empty device.
    SharedPreferences.resetStatic();
    SharedPreferencesStorePlatform.instance = QuotaStore(quota: 1024 * 1024);
    final empty = await BasketStore.load();
    for (final c in store.savedCarts) {
      server.table('a@x.at').write(SyncKind.cart, c.id, c.toJson());
    }
    final account = AccountService(empty, SupabaseBackend());
    await account.verifyCode('a@x.at', '123456');
    final status = account.status;
    await empty.setCountry(empty.country);
    await settle();
    print('signing in with ${store.savedCarts.length} carts: status $status; '
        'state writes after a later change: '
        '${server.log.where((e) => e.what.startsWith('POST')).length}');
    expect(status, SyncStatus.synced);
  });

  String figures(ChoiceStats s) => [
        for (final b in [s.thisMonth, s.thisYear, s.allTime])
          '${b.byGrade.values.toList()} not rated ${b.notRated}'
      ].join(' | ');

  test('year-closing-with-full-storage-on-a-device', () async {
    final storage = QuotaStore();
    SharedPreferences.resetStatic();
    SharedPreferencesStorePlatform.instance = storage;
    final store = await BasketStore.load();
    await store.add(apple);
    await store.saveCart(now: DateTime(2026, 5, 1));
    await store.add(pear);
    await store.saveCart(now: DateTime(2026, 6, 1));
    // Full: no room for a new key, room to make one smaller.
    storage.quota = storage.used + 5;
    final jan = DateTime(2027, 1, 2);
    final before = figures(store.choiceStats(now: jan));
    await store.archivePastYears(now: jan);
    final now = figures(store.choiceStats(now: jan));
    SharedPreferences.resetStatic();
    final again = await BasketStore.load();
    print('figures before: $before\nafter: $now\nafter a reload: '
        '${figures(again.choiceStats(now: jan))}; carts after a reload: '
        '${again.savedCarts.length}; told: ${store.storageFull}');
    expect(now, before);
    expect(figures(again.choiceStats(now: jan)), before);
    expect(store.storageFull, isTrue);
  });

  test('year-closing-with-full-storage-in-an-account', () async {
    final storage = QuotaStore();
    SharedPreferences.resetStatic();
    SharedPreferencesStorePlatform.instance = storage;
    final store = await BasketStore.load();
    final account = AccountService(store, SupabaseBackend())
      ..now = () => DateTime(2026, 12, 22);
    await account.verifyCode('y@x.at', '123456');
    await store.add(apple);
    await store.saveCart(now: DateTime(2026, 5, 1));
    await store.add(pear);
    await store.saveCart(now: DateTime(2026, 6, 1));
    await settle();
    account.dispose();
    storage.quota = storage.used + 5;
    final jan = DateTime(2027, 1, 2);
    final before = figures(store.choiceStats(now: jan));
    server.table('y@x.at').thisYear = 2027;
    final later = AccountService(store, SupabaseBackend())..now = () => jan;
    await later.start();
    await settle();
    later.dispose();
    SharedPreferences.resetStatic();
    final again = await BasketStore.load();
    final carts = [
      for (final e in server.table('y@x.at').rows.values)
        if (e.kind == SyncKind.cart && e.value != null) e.key
    ];
    print('figures before: $before\nafter: '
        '${figures(store.choiceStats(now: jan))}\nafter a reload: '
        '${figures(again.choiceStats(now: jan))}; carts in the account: '
        '${carts.length}; told: ${store.storageFull}; device carts: ${store.savedCarts.length}, totals: ${store.yearTotals.keys}, status: ${later.status}');
    expect(carts, isEmpty, reason: 'the account folded 2026');
    expect(figures(store.choiceStats(now: jan)), before);
    expect(figures(again.choiceStats(now: jan)), before);
  });

  test('info-clear-url-length', () async {
    final store = await freshStore();
    for (var i = 0; i < 1000; i++) {
      server
          .table('a@x.at')
          .write(SyncKind.cart, row(i)['id'] as String, row(i));
    }
    final account = AccountService(store, SupabaseBackend());
    await account.verifyCode('a@x.at', '123456');
    server.log.clear();
    await store.clearAll();
    await settle();
    print('"Clear my data" with 1000 carts: '
        '${server.log.where((e) => e.what.startsWith('POST')).map((e) => 'URL of ${e.url} characters, body of ${e.bytes} bytes')}');
  });

  test('info-saved-at-zone', () async {
    final store = await freshStore();
    final account = AccountService(store, SupabaseBackend());
    await account.verifyCode('a@x.at', '123456');
    await store.add(apple);
    final c = await store.saveCart();
    await settle();
    print('saved at ${c!.savedAt.toUtc().toIso8601String()} UTC; sent as '
        '${server.table('a@x.at').rows['cart:${c.id}']!.value!['saved_at']}');
  });
}
