import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/basket.dart';
import '../models/country.dart';
import '../models/product.dart';
import 'device_location.dart';

/// Keeps the basket, saved carts and scan history on the phone (plan 2.1).
/// When the person signs in, [AccountService] copies it to their account
/// and back, through [cloudData] and [applyRemote].
class BasketStore extends ChangeNotifier {
  BasketStore(this._prefs) {
    _basket = _readList(_basketKey, BasketItem.fromJson);
    _savedCarts = _readList(_cartsKey, SavedCart.fromJson);
    _history = _readList(_historyKey, ScanRecord.fromJson);
  }

  static Future<BasketStore> load() async =>
      BasketStore(await SharedPreferences.getInstance());

  static const _basketKey = 'basket_v1';
  static const _cartsKey = 'saved_carts_v1';
  static const _historyKey = 'scan_history_v1';
  static const _countryKey = 'country_v1';
  static const _changedKey = 'state_changed_at_v1';
  static const _syncedKey = 'synced_cart_ids_v1';
  static const _savedStateKey = 'state_saved_at_v1';
  static const _ownerKey = 'account_owner_v1';

  /// Older scans are dropped beyond this many.
  static const historyLimit = 100;

  final SharedPreferences _prefs;
  late List<BasketItem> _basket;
  late List<SavedCart> _savedCarts;
  late List<ScanRecord> _history;

  List<BasketItem> get basket => List.unmodifiable(_basket);

  /// Newest first.
  List<SavedCart> get savedCarts => List.unmodifiable(_savedCarts);

  /// Newest first.
  List<ScanRecord> get history => List.unmodifiable(_history);

  int get basketCount => _basket.fold(0, (sum, i) => sum + i.quantity);

  BasketSummary get basketSummary => BasketSummary.of(_basket);

  ChoiceStats choiceStats({DateTime? now}) =>
      ChoiceStats.of(_savedCarts, now: now);

  int quantityOf(String barcode) =>
      _basket
          .where((i) => i.product.barcode == barcode)
          .firstOrNull
          ?.quantity ??
      0;

  /// Adds one of [product], or one more if it is already in the basket.
  Future<void> add(Product product) =>
      setQuantity(product, quantityOf(product.barcode) + 1);

  /// Sets how many of [product] are in the basket; 0 or less removes it.
  Future<void> setQuantity(Product product, int quantity) async {
    final index =
        _basket.indexWhere((i) => i.product.barcode == product.barcode);
    if (quantity <= 0) {
      if (index >= 0) _basket.removeAt(index);
    } else if (index >= 0) {
      _basket[index] = _basket[index].copyWith(quantity: quantity);
    } else {
      _basket.add(BasketItem(product: product, quantity: quantity));
    }
    await _write(_basketKey, _basket);
  }

  Future<void> remove(String barcode) async {
    _basket.removeWhere((i) => i.product.barcode == barcode);
    await _write(_basketKey, _basket);
  }

  /// Saves the basket as a finished cart and empties it. Returns null when
  /// the basket is empty.
  Future<SavedCart?> saveCart({String? shopName, DateTime? now}) async {
    if (_basket.isEmpty) return null;
    final savedAt = now ?? DateTime.now();
    final shop = shopName?.trim();
    final cart = SavedCart(
      id: savedAt.microsecondsSinceEpoch.toString(),
      savedAt: savedAt,
      shopName: shop == null || shop.isEmpty ? null : shop,
      items: List.of(_basket),
    );
    _savedCarts.insert(0, cart);
    _basket.clear();
    await _write(_cartsKey, _savedCarts);
    await _write(_basketKey, _basket);
    return cart;
  }

  Future<void> deleteSavedCart(String id) async {
    _savedCarts.removeWhere((c) => c.id == id);
    await _write(_cartsKey, _savedCarts);
  }

  /// Where to look for better choices: the country the person picked or
  /// found with their location. Until then, a guess from the device's time
  /// zone (Europe/Vienna is Austria), else from its language setting, else
  /// Austria.
  Country get country =>
      Country.byCode(_prefs.getString(_countryKey)) ??
      Country.fromTimeZone(timeZone()) ??
      Country.fromLocale(PlatformDispatcher.instance.locale);

  /// True once the person picked a country or used their location.
  bool get countryChosen => _prefs.getString(_countryKey) != null;

  /// Where [country] reads the time zone; replaceable in tests.
  @visibleForTesting
  String? Function() timeZone = deviceTimeZone;

  Future<void> setCountry(Country country) async {
    await _prefs.setString(_countryKey, country.code);
    await _touch();
    notifyListeners();
  }

  /// Adds a scan to the top of the history. Scanning the same product again
  /// moves it to the top instead of listing it twice.
  Future<void> recordScan(Product product, {DateTime? now}) async {
    _history.removeWhere((r) => r.product.barcode == product.barcode);
    _history.insert(
        0, ScanRecord(product: product, scannedAt: now ?? DateTime.now()));
    if (_history.length > historyLimit) {
      _history.removeRange(historyLimit, _history.length);
    }
    await _write(_historyKey, _history);
  }

  /// "Clear my data" (plan 2.4): removes the basket, saved carts and history.
  /// With [forgetAccount], also whose data it was: for signing out.
  Future<void> clearAll({bool forgetAccount = false}) async {
    _basket.clear();
    _savedCarts.clear();
    _history.clear();
    await Future.wait([
      _prefs.remove(_basketKey),
      _prefs.remove(_cartsKey),
      _prefs.remove(_historyKey),
      _prefs.remove(_countryKey),
      _prefs.remove(_syncedKey),
      if (forgetAccount) ...[
        _prefs.remove(_savedStateKey),
        _prefs.remove(_ownerKey),
      ],
    ]);
    // Newer than the account's copy, so a signed-in person's account is
    // emptied too rather than filling this device again.
    await _touch();
    notifyListeners();
  }

  // ---- Account sync -------------------------------------------------------

  /// When the basket, history or country last changed on this device.
  DateTime? get stateChangedAt =>
      DateTime.tryParse(_prefs.getString(_changedKey) ?? '');

  Future<void> _touch() =>
      _prefs.setString(_changedKey, DateTime.now().toUtc().toIso8601String());

  /// Ids of the saved carts the account had at the last sync. A cart that
  /// is missing from the account but listed here was deleted on another
  /// device; one that isn't listed is new on this one.
  Set<String>? get syncedCartIds => _prefs.getStringList(_syncedKey)?.toSet();

  /// Remembers that the account has these carts, and the basket, history and
  /// country as they were at [stateChangedAt].
  Future<void> markSaved(Set<String> cartIds, DateTime? stateChangedAt) async {
    await _prefs.setStringList(_syncedKey, cartIds.toList());
    await _prefs.setString(
        _savedStateKey, stateChangedAt?.toUtc().toIso8601String() ?? '');
  }

  /// Whether this device has changes that the account doesn't have yet.
  bool get hasUnsavedChanges =>
      (_prefs.getString(_changedKey) ?? '') !=
          (_prefs.getString(_savedStateKey) ?? '') ||
      !setEquals(
          {for (final c in _savedCarts) c.id}, syncedCartIds ?? const {});

  /// The email address of the account this device's data belongs to. Null
  /// before the first sign-in.
  String? get owner => _prefs.getString(_ownerKey);

  Future<void> setOwner(String email) => _prefs.setString(_ownerKey, email);

  /// Everything an account keeps, as it is on this device now.
  CloudData get cloudData => CloudData(
        basket: basket,
        history: history,
        savedCarts: savedCarts,
        country: _prefs.getString(_countryKey),
        changedAt: stateChangedAt,
      );

  /// Combines the account's copy with this device's.
  ///
  /// Saved carts: the account's, plus carts made here since the last sync.
  /// The first time (just signed in) nothing was synced yet, so every cart
  /// on this device is kept. Basket, history and country: the newer side
  /// wins; the first time they are combined.
  Future<void> applyRemote(CloudData remote) async {
    final synced = syncedCartIds;
    final firstSync = synced == null;
    final remoteIds = {for (final c in remote.savedCarts) c.id};
    final carts = <SavedCart>[
      ...remote.savedCarts,
      for (final c in _savedCarts)
        if (!remoteIds.contains(c.id) && (firstSync || !synced.contains(c.id)))
          c,
    ]..sort((a, b) => b.savedAt.compareTo(a.savedAt));
    _savedCarts = carts;

    final localChanged = stateChangedAt;
    if (firstSync) {
      _basket = _mergeBaskets(_basket, remote.basket);
      _history = _mergeHistory(_history, remote.history);
      if (!countryChosen && remote.country != null) {
        await _prefs.setString(_countryKey, remote.country!);
      }
      await _touch();
    } else if (remote.changedAt != null &&
        (localChanged == null || remote.changedAt!.isAfter(localChanged))) {
      _basket = List.of(remote.basket);
      _history = List.of(remote.history);
      if (remote.country != null) {
        await _prefs.setString(_countryKey, remote.country!);
      }
      await _prefs.setString(
          _changedKey, remote.changedAt!.toUtc().toIso8601String());
    }
    await _prefs.setString(
        _cartsKey, jsonEncode([for (final c in _savedCarts) c.toJson()]));
    await _prefs.setString(
        _basketKey, jsonEncode([for (final i in _basket) i.toJson()]));
    await _prefs.setString(
        _historyKey, jsonEncode([for (final r in _history) r.toJson()]));
    notifyListeners();
  }

  /// Both baskets in one; a product in both keeps the larger quantity.
  static List<BasketItem> _mergeBaskets(
      List<BasketItem> local, List<BasketItem> remote) {
    final merged = List.of(local);
    for (final item in remote) {
      final i =
          merged.indexWhere((m) => m.product.barcode == item.product.barcode);
      if (i < 0) {
        merged.add(item);
      } else if (item.quantity > merged[i].quantity) {
        merged[i] = item;
      }
    }
    return merged;
  }

  /// Both histories in one, newest first, each product once.
  static List<ScanRecord> _mergeHistory(
      List<ScanRecord> local, List<ScanRecord> remote) {
    final byBarcode = <String, ScanRecord>{};
    for (final r in [...local, ...remote]) {
      final seen = byBarcode[r.product.barcode];
      if (seen == null || r.scannedAt.isAfter(seen.scannedAt)) {
        byBarcode[r.product.barcode] = r;
      }
    }
    final merged = byBarcode.values.toList()
      ..sort((a, b) => b.scannedAt.compareTo(a.scannedAt));
    return merged.take(historyLimit).toList();
  }

  List<T> _readList<T>(String key, T Function(Map<String, dynamic>) fromJson) {
    final raw = _prefs.getString(key);
    if (raw == null) return [];
    try {
      return [
        for (final e in jsonDecode(raw) as List)
          fromJson(e as Map<String, dynamic>)
      ];
    } catch (e) {
      // Unreadable data (for example from an older version) is dropped
      // rather than crashing the app on start.
      debugPrint('Could not read $key: $e');
      return [];
    }
  }

  Future<void> _write(String key, List<dynamic> items) async {
    if (key != _cartsKey) await _touch();
    notifyListeners();
    await _prefs.setString(
        key, jsonEncode([for (final i in items) i.toJson()]));
  }
}

/// What an account keeps: the same as this device, plus when the basket,
/// history or country last changed.
class CloudData {
  const CloudData({
    this.basket = const [],
    this.history = const [],
    this.savedCarts = const [],
    this.country,
    this.changedAt,
  });

  final List<BasketItem> basket;
  final List<ScanRecord> history;
  final List<SavedCart> savedCarts;
  final String? country;
  final DateTime? changedAt;
}
