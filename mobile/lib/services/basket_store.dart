import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/basket.dart';
import '../models/country.dart';
import '../models/product.dart';
import 'device_location.dart';

/// Keeps the basket, saved carts and scan history on the phone (plan 2.1).
/// Nothing is sent anywhere; there are no accounts (decision D1).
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
  Future<void> clearAll() async {
    _basket.clear();
    _savedCarts.clear();
    _history.clear();
    await Future.wait([
      _prefs.remove(_basketKey),
      _prefs.remove(_cartsKey),
      _prefs.remove(_historyKey),
      _prefs.remove(_countryKey),
    ]);
    notifyListeners();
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
    notifyListeners();
    await _prefs.setString(
        key, jsonEncode([for (final i in items) i.toJson()]));
  }
}
