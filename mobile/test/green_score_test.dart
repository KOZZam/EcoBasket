import 'package:ecobasket/models/green_score.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('GreenScore.parse', () {
    test('reads every official grade, A+ and F included', () {
      expect(GreenScore.parse('a-plus'), GreenScore.aPlus);
      expect(GreenScore.parse('a'), GreenScore.a);
      expect(GreenScore.parse('b'), GreenScore.b);
      expect(GreenScore.parse('c'), GreenScore.c);
      expect(GreenScore.parse('d'), GreenScore.d);
      expect(GreenScore.parse('e'), GreenScore.e);
      expect(GreenScore.parse('f'), GreenScore.f);
    });

    test('ignores case and spaces', () {
      expect(GreenScore.parse(' B '), GreenScore.b);
      expect(GreenScore.parse('A+'), GreenScore.aPlus);
    });

    test('keeps not-applicable apart from unknown', () {
      expect(GreenScore.parse('not-applicable'), GreenScore.notApplicable);
      expect(GreenScore.parse('unknown'), GreenScore.unknown);
    });

    test('missing or odd values become unknown, never E', () {
      for (final raw in [null, '', 'z', 42, 'a-minus']) {
        expect(GreenScore.parse(raw), GreenScore.unknown, reason: '$raw');
      }
    });
  });

  test('A+ and F are shown as they are', () {
    expect(GreenScore.aPlus.label, 'A+');
    expect(GreenScore.f.label, 'F');
  });

  test('unrated products show "Not rated"', () {
    expect(GreenScore.notApplicable.label, 'Not rated');
    expect(GreenScore.unknown.label, 'Not rated');
    expect(GreenScore.notApplicable.isRated, isFalse);
    expect(GreenScore.unknown.isRated, isFalse);
    expect(GreenScore.e.isRated, isTrue);
  });

  test('good choices are A+, A and B', () {
    expect(
      GreenScore.values.where((s) => s.isGoodChoice),
      [GreenScore.aPlus, GreenScore.a, GreenScore.b],
    );
  });

  test('code round-trips through parse', () {
    for (final score in GreenScore.values) {
      expect(GreenScore.parse(score.code), score);
    }
  });
}
