// The sync_entries table and the sync_push function of
// supabase/sync-v2.sql, in memory, for the fake servers of the tests. Keep
// it the same as the SQL.
import 'package:ecobasket/services/sync_rules.dart';

class SyncTable {
  /// Rows by [SyncEntry.id], in the order they were first written.
  final rows = <String, SyncEntry>{};

  /// The server's year for sync_archive; null leaves past years alone.
  int? thisYear;

  static int _rev = 0;

  /// When each row was last written (updated_at).
  final _writtenAt = <String, DateTime>{};

  /// What the year-end clearing removed from each row it emptied (folded).
  final _folded = <String, ({int year, Map<String, num> grades})>{};

  /// Writes a row as the server does: with the next rev.
  void write(SyncKind kind, String key, Map<String, dynamic>? value,
      {String? writer, ({int year, Map<String, num> grades})? folded}) {
    final e = SyncEntry(kind, key, value, ++_rev,
        writer: writer, folded: folded != null);
    rows[e.id] = e;
    _writtenAt[e.id] = DateTime.now();
    if (folded == null) {
      _folded.remove(e.id);
    } else {
      _folded[e.id] = folded;
    }
  }

  /// GET sync_entries?rev=gt.[since]&order=rev.asc&limit=[limit].
  List<SyncEntry> since(int since, int limit) =>
      (rows.values.where((e) => e.rev > since).toList()
            ..sort((a, b) => a.rev.compareTo(b.rev)))
          .take(limit)
          .toList();

  /// sync_push(changes).
  List<SyncEntry> push(List<SyncChange> changes) {
    for (final c in changes) {
      final cur = rows[c.id];
      if (cur == null) {
        write(c.kind, c.key, c.value, writer: c.device);
        continue;
      }
      var value = c.value;
      // A person deletes a row that the year-end clearing had emptied.
      if (value == null && cur.folded) {
        if (cur.kind == SyncKind.cart) _takeFromTotal(_folded[cur.id]!);
        write(c.kind, c.key, null, writer: c.device);
        continue;
      }
      final ownRow = cur.writer != null && cur.writer == c.device;
      if ((cur.rev != c.base && !ownRow) ||
          (cur.kind == SyncKind.cart && cur.value == null)) {
        value =
            resolveConcurrent(cur.kind, cur.value, value, folded: cur.folded);
      }
      if (!sameJson(value, cur.value)) {
        write(c.kind, c.key, value, writer: c.device);
      }
    }
    archive();
    final ids = {for (final c in changes) c.id};
    return [
      for (final e in rows.values)
        if (ids.contains(e.id)) e
    ];
  }

  /// sync_clear(seen, age, device): every row that was there when the person
  /// pressed "Clear my data" is marked deleted, with a new rev.
  List<SyncEntry> clear(ClearScope scope) {
    final pressed = DateTime.now().subtract(scope.age);
    final ids = [
      for (final e in rows.values)
        if (e.kind == SyncKind.year ||
            e.rev <= scope.seen ||
            !_writtenAt[e.id]!.isAfter(pressed) ||
            e.writer == scope.device)
          e.id
    ];
    for (final id in ids) {
      write(rows[id]!.kind, rows[id]!.key, null, writer: scope.device);
    }
    return [for (final id in ids) rows[id]!];
  }

  /// sync_subtract_grades on the year's total.
  void _takeFromTotal(({int year, Map<String, num> grades}) cart) {
    final total = rows[SyncEntry.idOf(SyncKind.year, '${cart.year}')]
        ?.value?['grades'] as Map?;
    if (total == null) return;
    write(SyncKind.year, '${cart.year}', {
      'grades': {
        for (final MapEntry(:key, :value) in total.entries)
          if ((value as num) - (cart.grades[key] ?? 0) > 0)
            key as String: value - (cart.grades[key] ?? 0),
      }
    });
  }

  /// sync_archive().
  void archive() {
    final year = thisYear;
    if (year == null) return;
    for (final e in rows.values.toList()) {
      if (e.kind == SyncKind.scan &&
          e.value != null &&
          (yearOf(e.value!['scanned_at']) ?? year) < year) {
        write(e.kind, e.key, null,
            folded: (year: yearOf(e.value!['scanned_at'])!, grades: const {}));
      }
    }
    final totals = <int, Map<String, num>>{};
    final folded = <(SyncEntry, int, Map<String, num>)>[];
    for (final e in rows.values) {
      final cartYear = yearOf(e.value?['saved_at']);
      if (e.kind != SyncKind.cart || cartYear == null || cartYear >= year) {
        continue;
      }
      if (!_readable(e.value!)) continue;
      final own = <String, num>{};
      folded.add((e, cartYear, own));
      final t = totals.putIfAbsent(cartYear, () => {});
      for (final i in e.value!['items'] as List) {
        final grade =
            ((i as Map)['product'] as Map)['green_score'] as String? ??
                'unknown';
        t[grade] = (t[grade] ?? 0) + quantityOf(i.cast());
        own[grade] = (own[grade] ?? 0) + quantityOf(i.cast());
      }
    }
    for (final MapEntry(key: y, value: grades) in totals.entries) {
      final old =
          rows[SyncEntry.idOf(SyncKind.year, '$y')]?.value?['grades'] as Map? ??
              {};
      final sum = <String, num>{
        for (final MapEntry(:key, :value) in old.entries)
          key as String: value as num,
      };
      for (final MapEntry(:key, :value) in grades.entries) {
        sum[key] = (sum[key] ?? 0) + value;
      }
      write(SyncKind.year, '$y', {'grades': sum});
    }
    for (final (e, cartYear, grades) in folded) {
      write(e.kind, e.key, null, folded: (year: cartYear, grades: grades));
    }
  }

  /// The basket, history and country of user_state, as older app versions
  /// last wrote them (or as they were when the script ran).
  var oldBasket = <Map<String, dynamic>>[];
  var oldHistory = <Map<String, dynamic>>[];
  String? oldCountry;

  /// sync_merge: a row an older app version sent, as a change made without
  /// knowing the latest value.
  void _merge(SyncKind kind, String key, Map<String, dynamic> value) {
    final cur = rows[SyncEntry.idOf(kind, key)];
    if (cur == null) return write(kind, key, value);
    final merged =
        resolveConcurrent(kind, cur.value, value, folded: cur.folded);
    if (!sameJson(merged, cur.value)) write(kind, key, merged);
  }

  /// An older app version upserts user_state; the trigger
  /// user_state_to_sync merges what this write changed.
  void oldAppWrite(
      {required List<Map<String, dynamic>> basket,
      required List<Map<String, dynamic>> history,
      String? country}) {
    void mergeChanged(SyncKind kind, List<Map<String, dynamic>> items,
        List<Map<String, dynamic>> before) {
      for (final item in items) {
        if (before.any((o) => sameJson(o, item))) continue;
        final barcode = (item['product'] as Map?)?['barcode'];
        if (barcode is String) _merge(kind, barcode, item);
      }
    }

    mergeChanged(SyncKind.basket, basket, oldBasket);
    mergeChanged(SyncKind.scan, history, oldHistory);
    if (country != null && country != oldCountry) {
      _merge(SyncKind.country, 'country', {'code': country});
    }
    oldBasket = basket;
    oldHistory = history;
    oldCountry = country;
  }

  /// The one-time copy at the end of supabase/sync-v2.sql: adds each item
  /// of user_state that has no row yet (on conflict do nothing).
  void copyOldTables() {
    void copy(SyncKind kind, List<Map<String, dynamic>> items) {
      for (final item in items) {
        final barcode = (item['product'] as Map?)?['barcode'];
        if (barcode is String &&
            !rows.containsKey(SyncEntry.idOf(kind, barcode))) {
          write(kind, barcode, item);
        }
      }
    }

    copy(SyncKind.basket, oldBasket);
    copy(SyncKind.scan, oldHistory);
    if (oldCountry case final c?
        when !rows.containsKey(SyncEntry.idOf(SyncKind.country, 'country'))) {
      write(SyncKind.country, 'country', {'code': c});
    }
  }

  /// sync_cart_readable.
  static bool _readable(Map<String, dynamic> cart) =>
      cart['id'] is String &&
      cart['items'] is List &&
      (cart['items'] as List).every((i) =>
          i is Map &&
          i['product'] is Map &&
          (i['product'] as Map)['barcode'] is String &&
          (i['product'] as Map)['name'] is String &&
          (i['quantity'] == null || i['quantity'] is int));
}
