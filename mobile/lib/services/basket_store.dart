import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/basket.dart';
import '../models/country.dart';
import '../models/product.dart';
import 'device_location.dart';
import 'sync_rules.dart';

/// The largest bound Random.nextInt accepts: 2^32. Written as a number, because
/// `1 << 32` is 0 in a web browser, where shifts work on 32 bits.
const _idSpan = 0x100000000;

/// Keeps the basket, saved carts and scan history on the phone (plan 2.1).
///
/// When the person signs in, [AccountService] keeps it the same as their
/// account, row by row (see sync_rules.dart). For that the store keeps a
/// small ledger: which rows changed here and aren't in the account yet
/// ([hasPendingChanges]), the rev of each row as the account last had it,
/// and the last rev this device has seen ([syncCursor]).
class BasketStore extends ChangeNotifier {
  BasketStore(this._prefs) {
    // The stored entries that can't be read, with their keys where known.
    final unread = <(SyncKind, String?)>[];
    _basket = _readList(_basketKey, BasketItem.fromJson,
        (e) => unread.add((SyncKind.basket, _barcodeOf(e))));
    _savedCarts = _readList(_cartsKey, SavedCart.fromJson, (e) {
      final id = e is Map ? e['id'] : null;
      unread.add((SyncKind.cart, id is String ? id : null));
    });
    _history = _readList(_historyKey, ScanRecord.fromJson,
        (e) => unread.add((SyncKind.scan, _barcodeOf(e))));
    _country = _prefs.getString(_countryKey);
    if (_prefs.getString(_clearKey) != null) {
      final clear = _readMap(_clearKey);
      _clear = (
        at: DateTime.parse(clear['at'] as String),
        seen: clear['seen'] as int,
      );
    }
    _pending = (_prefs.getStringList(_pendingKey) ?? const []).toSet();
    _revs = {
      for (final MapEntry(:key, :value) in _readMap(_revsKey).entries)
        if (value is int) key: value,
    };
    _yearTotals = {
      for (final MapEntry(:key, :value) in _readMap(_yearTotalsKey).entries)
        if (value is Map<String, dynamic>) key: value,
    };
    _keepInAccount(unread);
  }

  static String? _barcodeOf(Object? entry) {
    final product = entry is Map ? entry['product'] : null;
    final barcode = product is Map ? product['barcode'] : null;
    return barcode is String ? barcode : null;
  }

  /// An entry that can't be read is missing here, but it was not deleted, so
  /// no deletion may be sent to the account for it.
  void _keepInAccount(List<(SyncKind, String?)> unread) {
    _pending.removeAll([
      for (final (kind, key) in unread)
        if (key != null) SyncEntry.idOf(kind, key)
    ]);
    // A device from before sync v2 takes a cart it had saved, and no longer
    // has, as deleted (_prepareJoin). An unreadable cart is taken off that
    // list. Without its id, so is every cart that is missing here.
    final synced = _legacySynced;
    final carts = {
      for (final (kind, key) in unread)
        if (kind == SyncKind.cart) key
    };
    if (synced == null || carts.isEmpty) return;
    final kept = carts.contains(null)
        ? synced.intersection({for (final c in _savedCarts) c.id})
        : synced.difference(carts);
    if (kept.length == synced.length) return;
    // "Clear my data" still deletes them in the account.
    for (final id in synced.difference(kept)) {
      _revs.putIfAbsent(SyncEntry.idOf(SyncKind.cart, id), () => 0);
    }
    // A full storage sets [storageFull]; the next start does this again.
    _save(_revsKey, jsonEncode(_revs)).ignore();
    _save(_syncedKey, kept.toList()).ignore();
  }

  static Future<BasketStore> load() async =>
      BasketStore(await SharedPreferences.getInstance());

  static const _basketKey = 'basket_v1';
  static const _cartsKey = 'saved_carts_v1';
  static const _historyKey = 'scan_history_v1';
  static const _countryKey = 'country_v1';
  static const _ownerKey = 'account_owner_v1';
  static const _yearTotalsKey = 'year_totals_v1';
  static const _pendingKey = 'sync_pending_v2';
  static const _revsKey = 'sync_revs_v2';
  static const _cursorKey = 'sync_cursor_v2';
  static const _archiveAskedKey = 'archive_asked_v2';
  static const _clearKey = 'sync_clear_v2';
  static const _deviceKey = 'sync_device_v2';

  // Written by app versions before sync v2. Read at the first sync of the
  // new version, then removed.
  static const _changedKey = 'state_changed_at_v1';
  static const _syncedKey = 'synced_cart_ids_v1';
  static const _savedStateKey = 'state_saved_at_v1';

  /// Older scans are dropped beyond this many.
  static const historyLimit = 100;

  final SharedPreferences _prefs;
  late List<BasketItem> _basket;
  late List<SavedCart> _savedCarts;
  late List<ScanRecord> _history;
  String? _country;

  /// Past years, as one total per key: "2026" from the account, or
  /// "2026/<random>" folded on this device before it was signed in. Each
  /// value is {"grades": {"a": 3, "unknown": 1}}.
  late Map<String, Map<String, dynamic>> _yearTotals;

  /// Rows changed here that the account doesn't have yet, as
  /// [SyncEntry.id]s. Only kept while this device belongs to an account.
  late Set<String> _pending;

  /// The rev of each row as this device last saw it in the account.
  late Map<String, int> _revs;

  bool _storageFull = false;

  /// "Clear my data" that the account doesn't have yet: when it was pressed,
  /// and the highest rev this device had seen then.
  ({DateTime at, int seen})? _clear;

  String? _device;

  List<BasketItem> get basket => List.unmodifiable(_basket);

  /// Newest first.
  List<SavedCart> get savedCarts => List.unmodifiable(_savedCarts);

  /// Newest first.
  List<ScanRecord> get history => List.unmodifiable(_history);

  int get basketCount => _basket.fold(0, (sum, i) => sum + i.quantity);

  BasketSummary get basketSummary => BasketSummary.of(_basket);

  /// The totals of past years, whose carts were removed.
  Map<int, BasketSummary> get yearTotals {
    final totals = <int, BasketSummary>{};
    for (final MapEntry(:key, :value) in _yearTotals.entries) {
      final year = int.tryParse(key.split('/').first);
      final grades = value['grades'];
      if (year == null || grades is! Map) continue;
      final summary = BasketSummary.ofGrades({
        for (final MapEntry(:key, :value) in grades.entries)
          if (value is num) '$key': value,
      });
      totals[year] = totals[year] == null ? summary : totals[year]! + summary;
    }
    return totals;
  }

  ChoiceStats choiceStats({DateTime? now}) =>
      ChoiceStats.of(_savedCarts, now: now, yearTotals: yearTotals);

  /// True once writing to the browser's storage failed. What is on the
  /// screen is then kept in memory, and in the account if there is one.
  bool get storageFull => _storageFull;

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
    _track([SyncEntry.idOf(SyncKind.basket, product.barcode)]);
    notifyListeners();
    await _persist({_basketKey});
  }

  Future<void> remove(String barcode) async {
    _basket.removeWhere((i) => i.product.barcode == barcode);
    _track([SyncEntry.idOf(SyncKind.basket, barcode)]);
    notifyListeners();
    await _persist({_basketKey});
  }

  /// Saves the basket as a finished cart and empties it. Returns null when
  /// the basket is empty.
  ///
  /// Throws [StorageFull], with the basket as it was and no cart, when the
  /// browser's storage has no room for the cart.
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
    final cartId = SyncEntry.idOf(SyncKind.cart, cart.id);
    _track([
      cartId,
      for (final i in cart.items)
        SyncEntry.idOf(SyncKind.basket, i.product.barcode),
    ]);
    notifyListeners();
    try {
      await _persist({_cartsKey}, strict: true);
    } on StorageFull {
      // Put everything back as it was: the cart exists nowhere.
      _savedCarts.removeWhere((c) => c.id == cart.id);
      final added = {for (final i in _basket) i.product.barcode};
      _basket = [
        for (final i in cart.items)
          if (!added.contains(i.product.barcode)) i,
        ..._basket,
      ];
      _pending.remove(cartId);
      notifyListeners();
      await _persist({_cartsKey, _basketKey});
      rethrow;
    }
    await _persist({_basketKey});
    return cart;
  }

  Future<void> deleteSavedCart(String id) async {
    _savedCarts.removeWhere((c) => c.id == id);
    _track([SyncEntry.idOf(SyncKind.cart, id)]);
    notifyListeners();
    await _persist({_cartsKey});
  }

  /// Where to look for better choices: the country the person picked or
  /// found with their location. Until then, a guess from the device's time
  /// zone (Europe/Vienna is Austria), else from its language setting, else
  /// Austria.
  Country get country =>
      Country.byCode(_country) ??
      Country.fromTimeZone(timeZone()) ??
      Country.fromLocale(PlatformDispatcher.instance.locale);

  /// True once the person picked a country or used their location.
  bool get countryChosen => _country != null;

  /// Where [country] reads the time zone; replaceable in tests.
  @visibleForTesting
  String? Function() timeZone = deviceTimeZone;

  Future<void> setCountry(Country country) async {
    _country = country.code;
    _track([_countryId]);
    notifyListeners();
    await _persist({_countryKey});
  }

  /// Adds a scan to the top of the history. Scanning the same product again
  /// moves it to the top instead of listing it twice.
  Future<void> recordScan(Product product, {DateTime? now}) async {
    _putScan(ScanRecord(product: product, scannedAt: now ?? DateTime.now()));
    _track([SyncEntry.idOf(SyncKind.scan, product.barcode)]);
    notifyListeners();
    await _persist({_historyKey});
  }

  /// Once a year is over, on a device without an account: the year's carts
  /// are replaced by one total, so every [choiceStats] figure stays the
  /// same, and its scans are removed. In an account the server does this
  /// (sync_archive in supabase/sync-v2.sql).
  Future<void> archivePastYears({DateTime? now}) async {
    if (_tracking) return;
    final year = (now ?? DateTime.now()).year;
    final old = [
      for (final c in _savedCarts)
        if (c.savedAt.year < year) c
    ];
    if (old.isEmpty && !_history.any((r) => r.scannedAt.year < year)) return;
    final totalsBefore = {..._yearTotals};
    for (final c in old) {
      final key =
          _yearTotals.keys.firstWhere((k) => k.startsWith('${c.savedAt.year}/'),
              orElse: () => '${c.savedAt.year}/'
                  '${Random().nextInt(_idSpan).toRadixString(16)}');
      final grades = Map<String, dynamic>.of(
          (_yearTotals[key]?['grades'] as Map<String, dynamic>?) ?? {});
      for (final MapEntry(:key, :value)
          in BasketSummary.gradeCounts(c.items).entries) {
        grades[key] = ((grades[key] as num?) ?? 0) + value;
      }
      _yearTotals[key] = {'grades': grades};
    }
    // The totals first. Without room for them, nothing is folded: the
    // carts stay, so no figure is lost, and the next start tries again.
    try {
      await _persist({_yearTotalsKey}, strict: true);
    } on StorageFull {
      _yearTotals = totalsBefore;
      return;
    }
    _savedCarts.removeWhere((c) => c.savedAt.year < year);
    _history.removeWhere((r) => r.scannedAt.year < year);
    notifyListeners();
    await _persist({_cartsKey, _historyKey});
  }

  /// "Clear my data" (plan 2.4): removes the basket, saved carts, history,
  /// past years' totals and the country, here and, at the next sync, in the
  /// account. With [inAccount], for a signed-in person, the next sync also
  /// removes the account's rows that this device never had ([clearPending]).
  /// With [forgetAccount], also whose data it was and what this device knew
  /// of the account: for signing out.
  Future<void> clearAll(
      {bool forgetAccount = false, bool inAccount = false}) async {
    if (inAccount) {
      _clear = (
        at: DateTime.now().toUtc(),
        seen: _revs.values.fold(syncCursor, max),
      );
    }
    if (forgetAccount) {
      _clear = null;
      _device = null;
      _pending.clear();
      _revs.clear();
    } else if (_tracking) {
      // Everything here, and everything the account had as far as this
      // device knows, is deleted there too.
      for (final id in (joined ? null : _legacySynced) ?? const <String>{}) {
        _revs.putIfAbsent(SyncEntry.idOf(SyncKind.cart, id), () => 0);
      }
      _pending.addAll([..._localIds(), ..._revs.keys]);
    }
    _basket.clear();
    _savedCarts.clear();
    _history.clear();
    _yearTotals.clear();
    _country = null;
    notifyListeners();
    if (!forgetAccount) await _persist(const {});
    await Future.wait([
      _prefs.remove(_basketKey),
      _prefs.remove(_cartsKey),
      _prefs.remove(_historyKey),
      _prefs.remove(_countryKey),
      _prefs.remove(_yearTotalsKey),
      if (forgetAccount) ...[
        _prefs.remove(_pendingKey),
        _prefs.remove(_revsKey),
        _prefs.remove(_cursorKey),
        _prefs.remove(_archiveAskedKey),
        _prefs.remove(_ownerKey),
        _prefs.remove(_changedKey),
        _prefs.remove(_syncedKey),
        _prefs.remove(_savedStateKey),
        _prefs.remove(_clearKey),
        _prefs.remove(_deviceKey),
      ],
    ]);
    // After the removals, which make room for it.
    if (_clear case final clear? when inAccount) {
      try {
        await _save(_clearKey,
            jsonEncode({'at': clear.at.toIso8601String(), 'seen': clear.seen}));
      } on StorageFull {
        // [_clear] holds it until the app is closed.
        return;
      }
    }
  }

  /// Whether "Clear my data" still has to reach the account
  /// (sync_clear in supabase/sync-v2.sql).
  bool get clearPending => _clear != null;

  /// What the pending "Clear my data" removes from the account.
  ClearScope? get clearScope {
    final clear = _clear;
    if (clear == null) return null;
    final age = DateTime.now().toUtc().difference(clear.at);
    return ClearScope(seen: clear.seen, age: age, device: deviceId);
  }

  /// A random name for this device, sent with its changes. Without room to
  /// store it, it lasts until the app is closed.
  String get deviceId {
    if (_device != null) return _device!;
    var id = _prefs.getString(_deviceKey);
    if (id == null) {
      final random = Random.secure();
      id = [
        for (var i = 0; i < 4; i++)
          random.nextInt(_idSpan).toRadixString(16).padLeft(8, '0')
      ].join();
      _save(_deviceKey, id).ignore();
    }
    return _device = id;
  }

  /// Takes in the rows that sync_clear deleted. What was added here since
  /// clearing stays pending, on top of the new revs, so the next push keeps
  /// it. sync_clear stands for the deletions made here up to now, so they are
  /// not sent: they could remove what another device saved after the clear.
  Future<void> applyCleared(List<SyncEntry> rows) async {
    final dirty = <String>{};
    for (final r in rows) {
      _revs[r.id] = r.rev;
      if (_localValue(r.kind, r.key) != null && !_pending.contains(r.id)) {
        _setLocal(r.kind, r.key, null, dirty);
      }
    }
    _pending.removeWhere((id) {
      final (kind, key) = _parseId(id);
      return kind == null || _localValue(kind, key) == null;
    });
    _clear = null;
    if (dirty.isNotEmpty) notifyListeners();
    // Without the revs on disk, the next start must clear again.
    if (await _persist(dirty, ledgerFirst: false)) {
      await _prefs.remove(_clearKey);
    }
  }

  // ---- Account sync -------------------------------------------------------

  /// The email address of the account this device's data belongs to. Null
  /// before the first sign-in.
  String? get owner => _prefs.getString(_ownerKey);

  Future<void> setOwner(String email) => _prefs.setString(_ownerKey, email);

  /// True once this device has had every row of its account. Until then,
  /// the first sync combines this device's data with the account's.
  bool get joined => _prefs.getInt(_cursorKey) != null;

  /// The highest rev this device has seen.
  int get syncCursor => _prefs.getInt(_cursorKey) ?? 0;

  /// Whether some rows changed here and the account doesn't have them yet.
  bool get hasPendingChanges => _pending.isNotEmpty || clearPending;

  /// Whether this device has changes that the account doesn't have yet.
  bool get hasUnsavedChanges {
    if (hasPendingChanges) return true;
    if (joined) return false;
    final synced = _legacySynced;
    if (synced != null) {
      return (_prefs.getString(_changedKey) ?? '') !=
              (_prefs.getString(_savedStateKey) ?? '') ||
          !setEquals({for (final c in _savedCarts) c.id}, synced);
    }
    return _basket.isNotEmpty ||
        _savedCarts.isNotEmpty ||
        _history.isNotEmpty ||
        _yearTotals.isNotEmpty;
  }

  /// Whether to ask the account to fold past years (sync_archive): carts
  /// or scans of a past year, by this device's clock, are still here, and
  /// the account wasn't asked since the year was over for the server, or
  /// not in the last day.
  ///
  /// Only the server's clock decides what is folded. The server takes a
  /// year as over at 12:00 UTC on 1 January, so an ask before that folds
  /// nothing and is made again at the next start after it. A device whose
  /// clock is wrong asks at most once a day, and the server folds only
  /// what its own clock says.
  bool shouldAskArchive(DateTime now) {
    final year = now.year;
    if (!_savedCarts.any((c) => c.savedAt.year < year) &&
        !_history.any((r) => r.scannedAt.year < year)) {
      return false;
    }
    final asked = DateTime.tryParse(_prefs.getString(_archiveAskedKey) ?? '');
    if (asked == null) return true;
    final utc = now.toUtc();
    final over = DateTime.utc(year, 1, 1, 12);
    return asked.isAfter(utc) ||
        utc.difference(asked) >= const Duration(days: 1) ||
        (asked.isBefore(over) && !utc.isBefore(over));
  }

  /// Without room to note the ask, the next start asks again.
  Future<void> markArchiveAsked(DateTime now) async {
    try {
      await _save(_archiveAskedKey, now.toUtc().toIso8601String());
    } on StorageFull {
      return;
    }
  }

  /// The changes to send, each with the value its row has here now. A row
  /// that was added and removed here before the account ever had it is
  /// forgotten: there is nothing to delete.
  Future<List<SyncChange>> pendingChanges() async {
    final changes = <SyncChange>[];
    final dropped = <String>[];
    for (final id in _pending) {
      final (kind, key) = _parseId(id);
      final value = kind == null ? null : _localValue(kind, key);
      final base = _revs[id];
      if (kind == null || (value == null && base == null)) {
        dropped.add(id);
      } else {
        changes.add(SyncChange(kind, key, value, base, device: deviceId));
      }
    }
    if (dropped.isNotEmpty) {
      _pending.removeAll(dropped);
      await _persist(const {});
    }
    return changes;
  }

  /// Takes in the server's answer to [sent]. A row that changed here again
  /// meanwhile stays pending, on top of the new rev.
  ///
  /// Returns true when the server kept another value than the one sent for
  /// some row: another device changed it, or the server folded a past year.
  /// Other rows may then have changed too, such as a year's total.
  Future<bool> applyPushed(
      List<SyncChange> sent, List<SyncEntry> result) async {
    final stored = {for (final r in result) r.id: r};
    final dirty = <String>{};
    var differed = false;
    for (final c in sent) {
      final r = stored[c.id];
      if (r == null) continue;
      _revs[c.id] = r.rev;
      if (sameJson(r.value, c.value)) {
        if (sameJson(_localValue(c.kind, c.key), c.value)) {
          _pending.remove(c.id);
        }
        continue;
      }
      differed = true;
      if (sameJson(_localValue(c.kind, c.key), c.value)) {
        _pending.remove(c.id);
        _setLocal(r.kind, r.key, r.value, dirty);
      }
    }
    if (dirty.isNotEmpty) notifyListeners();
    await _persist(dirty, ledgerFirst: false);
    return differed;
  }

  /// Takes in the account's rows with a rev above [syncCursor], up to
  /// [cursor].
  ///
  /// A row that didn't change here replaces this device's copy. A row that
  /// changed here too follows [resolveConcurrent]. The first time ([joined]
  /// is false), everything on this device is added to the account, and a row
  /// that this device has, the account doesn't, and that didn't change here
  /// was deleted in the account and goes here too.
  Future<void> applyPulled(List<SyncEntry> entries, int cursor) async {
    final first = !joined;
    if (first) _prepareJoin();
    final seen = <String>{};
    final dirty = <String>{};
    for (final r in entries) {
      final id = r.id;
      seen.add(id);
      if (!_pending.contains(id)) {
        if (_setLocal(r.kind, r.key, r.value, dirty)) _revs[id] = r.rev;
        continue;
      }
      final known = _revs[id];
      _revs[id] = r.rev;
      // Our own write, whether or not its answer arrived: the change here
      // came after it.
      if (known == r.rev || r.writer == deviceId) continue;
      final local = _localValue(r.kind, r.key);
      // A deletion here of a row the year-end clearing emptied is still sent,
      // so the server takes a deleted cart out of its year's total.
      if (r.folded && local == null) continue;
      // Joining, what this device has counts as added after the account's
      // deletions. Otherwise both sides changed without knowing each other.
      final kept = first && known == null && r.value == null
          ? local
          : resolveConcurrent(r.kind, r.value, local, folded: r.folded);
      if (sameJson(kept, r.value)) _pending.remove(id);
      _setLocal(r.kind, r.key, kept, dirty);
    }
    if (first) {
      for (final id in _localIds()) {
        if (seen.contains(id) || _pending.contains(id)) continue;
        final (kind, key) = _parseId(id);
        if (kind != null) _setLocal(kind, key, null, dirty);
      }
    }
    if (dirty.isNotEmpty) notifyListeners();
    final written = await _persist(dirty, ledgerFirst: false);
    // Without the rows on disk, the next start must fetch them again.
    if (!written) return;
    await _prefs.setInt(_cursorKey, cursor);
    if (first) {
      await Future.wait([
        _prefs.remove(_changedKey),
        _prefs.remove(_syncedKey),
        _prefs.remove(_savedStateKey),
      ]);
    }
  }

  /// Before the first sync of this device with its account, marks what must
  /// go to the account. A device that synced with an app version before
  /// sync v2 knows which carts the account had, and whether its basket,
  /// history and country were saved.
  void _prepareJoin() {
    final synced = _legacySynced;
    if (synced == null) {
      _pending.addAll(_localIds());
      return;
    }
    final here = {for (final c in _savedCarts) c.id};
    for (final c in _savedCarts) {
      if (!synced.contains(c.id)) {
        _pending.add(SyncEntry.idOf(SyncKind.cart, c.id));
      }
    }
    for (final id in synced) {
      if (here.contains(id)) continue;
      // Deleted here while the account still had it.
      final cartId = SyncEntry.idOf(SyncKind.cart, id);
      _pending.add(cartId);
      _revs.putIfAbsent(cartId, () => 0);
    }
    final stateSaved = (_prefs.getString(_changedKey) ?? '') ==
        (_prefs.getString(_savedStateKey) ?? '');
    if (!stateSaved) {
      _pending.addAll([
        for (final id in _localIds())
          if (!id.startsWith('${SyncKind.cart.name}:')) id
      ]);
    }
  }

  static final _countryId = SyncEntry.idOf(SyncKind.country, 'country');

  /// Whether changes are recorded for the account: once this device belongs
  /// to one, or synced with one before sync v2.
  bool get _tracking => owner != null || _legacySynced != null;

  Set<String>? get _legacySynced => _prefs.getStringList(_syncedKey)?.toSet();

  void _track(Iterable<String> ids) {
    if (_tracking) _pending.addAll(ids);
  }

  static (SyncKind?, String) _parseId(String id) {
    final colon = id.indexOf(':');
    if (colon < 0) return (null, id);
    return (
      SyncKind.values.asNameMap()[id.substring(0, colon)],
      id.substring(colon + 1)
    );
  }

  List<String> _localIds() => [
        for (final i in _basket)
          SyncEntry.idOf(SyncKind.basket, i.product.barcode),
        for (final r in _history)
          SyncEntry.idOf(SyncKind.scan, r.product.barcode),
        for (final c in _savedCarts) SyncEntry.idOf(SyncKind.cart, c.id),
        if (_country != null) _countryId,
        for (final k in _yearTotals.keys) SyncEntry.idOf(SyncKind.year, k),
      ];

  Map<String, dynamic>? _localValue(SyncKind kind, String key) =>
      switch (kind) {
        SyncKind.basket =>
          _basket.where((i) => i.product.barcode == key).firstOrNull?.toJson(),
        SyncKind.scan =>
          _history.where((r) => r.product.barcode == key).firstOrNull?.toJson(),
        SyncKind.cart =>
          _savedCarts.where((c) => c.id == key).firstOrNull?.toJson(),
        SyncKind.country => _country == null ? null : {'code': _country},
        SyncKind.year => _yearTotals[key],
      };

  /// Puts one row on this device; null deletes it. Adds the storage key it
  /// changed to [dirty]. Returns false, with nothing changed, when this app
  /// version can't read the row.
  bool _setLocal(SyncKind kind, String key, Map<String, dynamic>? value,
      Set<String> dirty) {
    try {
      switch (kind) {
        case SyncKind.basket:
          final item = value == null ? null : BasketItem.fromJson(value);
          if (item != null && item.product.barcode != key) return false;
          final i = _basket.indexWhere((b) => b.product.barcode == key);
          if (item == null) {
            if (i >= 0) _basket.removeAt(i);
          } else if (i >= 0) {
            _basket[i] = item;
          } else {
            _basket.add(item);
          }
          dirty.add(_basketKey);
        case SyncKind.scan:
          final scan = value == null ? null : ScanRecord.fromJson(value);
          if (scan != null && scan.product.barcode != key) return false;
          if (scan == null) {
            _history.removeWhere((r) => r.product.barcode == key);
          } else {
            _putScan(scan);
          }
          dirty.add(_historyKey);
        case SyncKind.cart:
          final cart = value == null ? null : SavedCart.fromJson(value);
          if (cart != null && cart.id != key) return false;
          _savedCarts.removeWhere((c) => c.id == key);
          if (cart != null) {
            final at =
                _savedCarts.indexWhere((c) => c.savedAt.isBefore(cart.savedAt));
            _savedCarts.insert(at < 0 ? _savedCarts.length : at, cart);
          }
          dirty.add(_cartsKey);
        case SyncKind.country:
          final code = value?['code'];
          if (value != null && code is! String) return false;
          _country = code as String?;
          dirty.add(_countryKey);
        case SyncKind.year:
          if (value != null && value['grades'] is! Map) return false;
          if (value == null) {
            _yearTotals.remove(key);
          } else {
            _yearTotals[key] = value;
          }
          dirty.add(_yearTotalsKey);
      }
      return true;
    } catch (e) {
      debugPrint('Skipped an account row $kind $key: $e');
      return false;
    }
  }

  /// Puts [scan] in the history, newest first, each product once.
  void _putScan(ScanRecord scan) {
    _history.removeWhere((r) => r.product.barcode == scan.product.barcode);
    final at = _history.indexWhere((r) => r.scannedAt.isBefore(scan.scannedAt));
    _history.insert(at < 0 ? _history.length : at, scan);
    if (_history.length > historyLimit) {
      // Dropped for room, not deleted: the account keeps them.
      for (final r in _history.sublist(historyLimit)) {
        _pending.remove(SyncEntry.idOf(SyncKind.scan, r.product.barcode));
      }
      _history.removeRange(historyLimit, _history.length);
    }
  }

  /// Writes the storage keys in [dirty], and the ledger: before them for a
  /// change made here (a pending mark without its change is harmless), after
  /// them for rows from the account (rows without their ledger entry are
  /// fetched again). Returns false when a write failed. With [strict], a
  /// failed write throws [StorageFull] instead.
  Future<bool> _persist(Set<String> dirty,
      {bool ledgerFirst = true, bool strict = false}) async {
    var ok = true;
    Future<void> write(String key, Object? value) async {
      try {
        await _save(key, value);
      } on StorageFull {
        ok = false;
        if (strict) rethrow;
      }
    }

    Future<void> ledger() async {
      if (!_tracking && _pending.isEmpty && _revs.isEmpty) return;
      await write(_pendingKey, _pending.toList());
      await write(_revsKey, jsonEncode(_revs));
    }

    if (ledgerFirst) await ledger();
    // A year's total before the carts and scans it replaces: when the total
    // can't be kept, the stored carts and scans stay as they were, so no
    // figure is lost after a reload.
    var totalsKept = true;
    if (dirty.contains(_yearTotalsKey)) {
      try {
        await _save(_yearTotalsKey, jsonEncode(_yearTotals));
      } on StorageFull {
        ok = false;
        totalsKept = false;
        if (strict) rethrow;
      }
    }
    for (final key in dirty) {
      if (key == _yearTotalsKey ||
          (!totalsKept && (key == _cartsKey || key == _historyKey))) {
        continue;
      }
      await write(
          key,
          switch (key) {
            _basketKey => jsonEncode([for (final i in _basket) i.toJson()]),
            _cartsKey => jsonEncode([for (final c in _savedCarts) c.toJson()]),
            _historyKey => jsonEncode([for (final r in _history) r.toJson()]),
            _countryKey => _country,
            _ => throw ArgumentError.value(key),
          });
    }
    if (!ledgerFirst) await ledger();
    return ok;
  }

  /// Writes one value; null removes it. Throws [StorageFull] when the
  /// browser refuses it.
  Future<void> _save(String key, Object? value) async {
    try {
      if (value == null) {
        await _prefs.remove(key);
      } else if (value is bool) {
        await _prefs.setBool(key, value);
      } else if (value is String) {
        await _prefs.setString(key, value);
      } else {
        await _prefs.setStringList(key, value as List<String>);
      }
    } catch (e) {
      debugPrint('Could not save $key: $e');
      if (!_storageFull) {
        _storageFull = true;
        notifyListeners();
      }
      throw const StorageFull();
    }
  }

  /// Reads a stored list. An entry that can't be read (for example from an
  /// older version) is left out on its own; the others are kept. [onUnread]
  /// gets each entry left out, or null when the whole list can't be read.
  List<T> _readList<T>(String key, T Function(Map<String, dynamic>) fromJson,
      void Function(Object?) onUnread) {
    final raw = _prefs.getString(key);
    if (raw == null) return [];
    final Object? list;
    try {
      list = jsonDecode(raw);
    } catch (e) {
      debugPrint('Could not read $key: $e');
      onUnread(null);
      return [];
    }
    if (list is! List) {
      onUnread(null);
      return [];
    }
    final items = <T>[];
    for (final e in list) {
      try {
        items.add(fromJson(e as Map<String, dynamic>));
      } catch (err) {
        debugPrint('Skipped an entry of $key: $err');
        onUnread(e);
      }
    }
    return items;
  }

  Map<String, dynamic> _readMap(String key) {
    try {
      return Map<String, dynamic>.from(
          jsonDecode(_prefs.getString(key) ?? '{}') as Map);
    } catch (e) {
      debugPrint('Could not read $key: $e');
      return {};
    }
  }
}

/// The browser's storage for this site is full, so a change couldn't be
/// kept on this device.
class StorageFull implements Exception {
  const StorageFull();

  @override
  String toString() => 'The browser\'s storage for EcoBasket is full.';
}
