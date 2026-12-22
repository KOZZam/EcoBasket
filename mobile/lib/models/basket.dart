import 'green_score.dart';
import 'product.dart';

/// One product line in the basket.
class BasketItem {
  final Product product;
  final int quantity;

  const BasketItem({required this.product, this.quantity = 1});

  BasketItem copyWith({int? quantity}) =>
      BasketItem(product: product, quantity: quantity ?? this.quantity);

  Map<String, dynamic> toJson() =>
      {'product': product.toJson(), 'quantity': quantity};

  factory BasketItem.fromJson(Map<String, dynamic> json) => BasketItem(
        product: Product.fromJson(json['product'] as Map<String, dynamic>),
        quantity: json['quantity'] as int? ?? 1,
      );
}

/// A finished basket the person saved after shopping.
class SavedCart {
  final String id;
  final DateTime savedAt;

  /// Typed by the person, for example "Billa am Naschmarkt". Never detected.
  final String? shopName;
  final List<BasketItem> items;

  const SavedCart({
    required this.id,
    required this.savedAt,
    this.shopName,
    required this.items,
  });

  BasketSummary get summary => BasketSummary.of(items);

  Map<String, dynamic> toJson() => {
        'id': id,
        'saved_at': savedAt.toIso8601String(),
        'shop_name': shopName,
        'items': [for (final i in items) i.toJson()],
      };

  factory SavedCart.fromJson(Map<String, dynamic> json) => SavedCart(
        id: json['id'] as String,
        savedAt: DateTime.parse(json['saved_at'] as String),
        shopName: json['shop_name'] as String?,
        items: [
          for (final i in json['items'] as List)
            BasketItem.fromJson(i as Map<String, dynamic>)
        ],
      );
}

/// One scanned product in the scan history.
class ScanRecord {
  final Product product;
  final DateTime scannedAt;

  const ScanRecord({required this.product, required this.scannedAt});

  Map<String, dynamic> toJson() =>
      {'product': product.toJson(), 'scanned_at': scannedAt.toIso8601String()};

  factory ScanRecord.fromJson(Map<String, dynamic> json) => ScanRecord(
        product: Product.fromJson(json['product'] as Map<String, dynamic>),
        scannedAt: DateTime.parse(json['scanned_at'] as String),
      );
}

/// How a set of products splits across the Green-Score grades (plan 2.3).
///
/// Counts are by quantity: two jars of the same product count twice.
/// Products that are not rated are left out of the split and the share,
/// and counted separately so the screen can say how many there are.
class BasketSummary {
  /// Number of rated products per grade. Every rated grade is present.
  final Map<GreenScore, int> byGrade;
  final int notRated;

  const BasketSummary._(this.byGrade, this.notRated);

  factory BasketSummary.of(Iterable<BasketItem> items) {
    final byGrade = {
      for (final g in GreenScore.values)
        if (g.isRated) g: 0,
    };
    var notRated = 0;
    for (final item in items) {
      final grade = item.product.greenScore;
      if (grade.isRated) {
        byGrade[grade] = byGrade[grade]! + item.quantity;
      } else {
        notRated += item.quantity;
      }
    }
    return BasketSummary._(Map.unmodifiable(byGrade), notRated);
  }

  /// From counts per grade code, as a past year's total keeps them:
  /// {"a": 3, "unknown": 1}. See [gradeCounts].
  factory BasketSummary.ofGrades(Map<String, num> counts) {
    final byGrade = {
      for (final g in GreenScore.values)
        if (g.isRated) g: 0,
    };
    var notRated = 0;
    for (final MapEntry(:key, :value) in counts.entries) {
      final grade = GreenScore.parse(key);
      if (grade.isRated) {
        byGrade[grade] = byGrade[grade]! + value.toInt();
      } else {
        notRated += value.toInt();
      }
    }
    return BasketSummary._(Map.unmodifiable(byGrade), notRated);
  }

  /// How many products of each grade code [items] hold, by quantity. What a
  /// past year's total keeps of its carts.
  static Map<String, int> gradeCounts(Iterable<BasketItem> items) {
    final counts = <String, int>{};
    for (final item in items) {
      final code = item.product.greenScore.code;
      counts[code] = (counts[code] ?? 0) + item.quantity;
    }
    return counts;
  }

  BasketSummary operator +(BasketSummary other) => BasketSummary._(
      Map.unmodifiable({
        for (final MapEntry(:key, :value) in byGrade.entries)
          key: value + other.byGrade[key]!,
      }),
      notRated + other.notRated);

  int get rated => byGrade.values.fold(0, (a, b) => a + b);

  int get goodChoices => byGrade.entries
      .where((e) => e.key.isGoodChoice)
      .fold(0, (sum, e) => sum + e.value);

  /// Share of rated products graded A+, A or B, from 0 to 1.
  /// Null when nothing is rated, so the screen never shows a made-up 0 %.
  double? get goodShare => rated == 0 ? null : goodChoices / rated;

  /// The share as a whole percentage, such as "67 %", or null.
  String? get goodSharePercent =>
      goodShare == null ? null : '${(goodShare! * 100).round()} %';
}

/// The Home screen figures: share of A and B choices this month, this year
/// and since the first saved basket (Figma 3, "Your foodprint").
///
/// The carts of past years are replaced by one total per year
/// ([BasketStore.yearTotals]), which count towards "since the start".
class ChoiceStats {
  final BasketSummary thisMonth;
  final BasketSummary thisYear;
  final BasketSummary allTime;

  const ChoiceStats(this.thisMonth, this.thisYear, this.allTime);

  factory ChoiceStats.of(Iterable<SavedCart> carts,
      {DateTime? now, Map<int, BasketSummary> yearTotals = const {}}) {
    final today = now ?? DateTime.now();
    Iterable<BasketItem> itemsWhere(bool Function(DateTime) test) =>
        carts.where((c) => test(c.savedAt)).expand((c) => c.items);
    final empty = BasketSummary.of(const []);
    return ChoiceStats(
      BasketSummary.of(
          itemsWhere((d) => d.year == today.year && d.month == today.month)),
      BasketSummary.of(itemsWhere((d) => d.year == today.year)) +
          (yearTotals[today.year] ?? empty),
      yearTotals.values.fold(
          BasketSummary.of(carts.expand((c) => c.items)), (a, b) => a + b),
    );
  }
}
