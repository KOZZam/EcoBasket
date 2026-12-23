/// The rows that account sync exchanges, and the rule for conflicts. The
/// server has the same rows and rule in supabase/sync-v2.sql.
library;

/// What a [SyncEntry] holds. The names are the `kind` values of the
/// sync_entries table.
enum SyncKind { basket, scan, cart, country, year }

/// One row of the account: a basket item, a scan, a saved cart, the country
/// or a past year's total.
class SyncEntry {
  const SyncEntry(this.kind, this.key, this.value, this.rev,
      {this.writer, this.folded = false});

  final SyncKind kind;

  /// The barcode, the cart id, "country", or the year such as "2026".
  final String key;

  /// As the app stores the item, such as [BasketItem.toJson]. Null when it
  /// was deleted.
  final Map<String, dynamic>? value;

  /// Given by the server on every write; higher is newer.
  final int rev;

  /// The device whose change the server stored last, or null when the server
  /// or an older app version wrote the row.
  final String? writer;

  /// True while the row is empty because the year-end clearing emptied it,
  /// and not because a person deleted it.
  final bool folded;

  /// [kind] and [key] in one string, such as "basket:4000001".
  String get id => idOf(kind, key);

  static String idOf(SyncKind kind, String key) => '${kind.name}:$key';
}

/// A change this device sends.
class SyncChange {
  const SyncChange(this.kind, this.key, this.value, this.base, {this.device});

  final SyncKind kind;
  final String key;

  /// The new value; null to delete.
  final Map<String, dynamic>? value;

  /// The rev of the row this device last saw, or null if it saw none.
  final int? base;

  /// This device's id. The server takes a change to a row that this device
  /// wrote last as made on the latest value, also when the device never got
  /// the answer to that write.
  final String? device;

  String get id => SyncEntry.idOf(kind, key);

  Map<String, dynamic> toJson() => {
        'kind': kind.name,
        'key': key,
        'value': value,
        'base': base,
        'device': device,
      };
}

/// What "Clear my data" removes from the account: what was there when the
/// person pressed it, as sync_clear in supabase/sync-v2.sql reads it.
class ClearScope {
  const ClearScope(
      {required this.seen, required this.age, required this.device});

  /// The highest rev this device had seen.
  final int seen;

  /// How long ago the person pressed it. An age, so the server's clock dates
  /// the press, and a wrong device clock setting doesn't matter.
  final Duration age;

  final String device;
}

/// One page of rows from the server.
class SyncPage {
  const SyncPage(this.entries, this.lastRev);

  /// The readable rows of the page, oldest rev first.
  final List<SyncEntry> entries;

  /// The rev of the page's last row, readable or not. Null when the page is
  /// empty, which means there is nothing newer.
  final int? lastRev;
}

/// The value to keep when [incoming] was written without knowing [current],
/// as sync_resolve in supabase/sync-v2.sql decides it:
///
/// - A deletion (null) wins. The year-end clearing is not one: a scan wins
///   over a row that is empty because of it ([folded]).
/// - Basket: the higher quantity wins (decided by the person, 22 Dec 2026).
/// - Scan: the newer scan wins.
/// - Country: [incoming] wins; it reaches the server last.
/// - Cart and year: they don't change once written, so [current] stays.
Map<String, dynamic>? resolveConcurrent(SyncKind kind,
    Map<String, dynamic>? current, Map<String, dynamic>? incoming,
    {bool folded = false}) {
  if (folded && kind == SyncKind.scan) return incoming;
  if (current == null || incoming == null) return null;
  switch (kind) {
    case SyncKind.basket:
      return quantityOf(incoming) > quantityOf(current) ? incoming : current;
    case SyncKind.scan:
      final a = '${incoming['scanned_at']}';
      final b = '${current['scanned_at']}';
      return a.compareTo(b) > 0 ? incoming : current;
    case SyncKind.country:
      return incoming;
    case SyncKind.cart:
    case SyncKind.year:
      return current;
  }
}

/// How many of a basket item a stored value holds; a missing quantity is 1,
/// as in [BasketItem.fromJson].
num quantityOf(Map<String, dynamic> item) {
  final q = item['quantity'];
  return q is num ? q : 1;
}

/// The year of a date the app stored, such as "2026-12-22T17:28:49.102614",
/// or null when it has none. As sync_year in supabase/sync-v2.sql.
int? yearOf(Object? stamp) {
  if (stamp is! String || !RegExp(r'^\d{4}-').hasMatch(stamp)) return null;
  return int.parse(stamp.substring(0, 4));
}

/// Whether two JSON values are the same. The server may send the keys of an
/// object in another order.
bool sameJson(Object? a, Object? b) {
  if (a is Map && b is Map) {
    if (a.length != b.length) return false;
    for (final e in a.entries) {
      if (!b.containsKey(e.key) || !sameJson(e.value, b[e.key])) return false;
    }
    return true;
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!sameJson(a[i], b[i])) return false;
    }
    return true;
  }
  return a == b;
}
