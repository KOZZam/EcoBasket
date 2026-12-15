/// The Green-Score (formerly Eco-Score) grade that Open Food Facts gives a
/// product's environmental impact.
///
/// The official scale runs A+, A, B, C, D, E, F. Some categories, such as
/// mineral water and soft drinks, are deliberately not scored
/// ([notApplicable]); others simply lack enough data yet ([unknown]).
///
/// Decision (plan task 1.3): A+ and F are shown as they are, so the app
/// matches the grade people see on the Open Food Facts page it links to.
enum GreenScore {
  aPlus('A+'),
  a('A'),
  b('B'),
  c('C'),
  d('D'),
  e('E'),
  f('F'),
  notApplicable('Not rated'),
  unknown('Not rated');

  const GreenScore(this.label);

  /// Text for the score badge. Never a colour alone.
  final String label;

  /// True for an actual letter grade, false for "Not rated".
  bool get isRated => this != notApplicable && this != unknown;

  /// True for A+, A and B: the grades counted as a good choice.
  bool get isGoodChoice => this == aPlus || this == a || this == b;

  /// Reads the grade string Open Food Facts sends, such as "a-plus", "b",
  /// "not-applicable" or "unknown". Anything unrecognised, empty or missing
  /// becomes [unknown], never an E or a zero.
  static GreenScore parse(Object? raw) {
    if (raw is! String) return unknown;
    switch (raw.trim().toLowerCase()) {
      case 'a-plus':
      case 'a+':
        return aPlus;
      case 'a':
        return a;
      case 'b':
        return b;
      case 'c':
        return c;
      case 'd':
        return d;
      case 'e':
        return e;
      case 'f':
        return f;
      case 'not-applicable':
        return notApplicable;
      default:
        return unknown;
    }
  }

  /// The value [parse] reads back, used when saving to the phone.
  String get code => switch (this) {
        aPlus => 'a-plus',
        notApplicable => 'not-applicable',
        unknown => 'unknown',
        _ => name,
      };
}
