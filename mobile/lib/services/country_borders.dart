import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';

import '../models/country.dart';

/// Finds the country at a position, on the device, so the position itself
/// is never sent anywhere.
///
/// The borders in assets/data/country_borders.json come from Natural Earth
/// (1:50m, public domain), cut to the countries in [Country.all] and
/// simplified to about 1 km, which is plenty to tell countries apart.
class CountryBorders {
  CountryBorders(this._rings);

  /// For each country code, its outlines as lists of [longitude, latitude].
  final Map<String, List<List<List<double>>>> _rings;

  static Future<CountryBorders> load([AssetBundle? bundle]) async {
    final raw = await (bundle ?? rootBundle)
        .loadString('assets/data/country_borders.json');
    return CountryBorders.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  factory CountryBorders.fromJson(Map<String, dynamic> json) => CountryBorders({
        for (final MapEntry(:key, :value) in json.entries)
          key: [
            for (final ring in value as List)
              [
                for (final point in ring as List)
                  [
                    ((point as List)[0] as num).toDouble(),
                    (point[1] as num).toDouble(),
                  ],
              ],
          ],
      });

  /// The country at [latitude], [longitude], or null outside the list.
  ///
  /// At this scale some coasts, islands and harbours fall just outside
  /// every outline (Manhattan, for example), so a point within about
  /// 50 km of a border point counts for the nearest country.
  Country? at(double latitude, double longitude) {
    for (final MapEntry(:key, :value) in _rings.entries) {
      for (final ring in value) {
        if (_inside(ring, longitude, latitude)) return Country.byCode(key);
      }
    }
    String? nearest;
    var best = _nearEnough * _nearEnough;
    // Degrees of longitude shrink towards the poles.
    final xScale = cos(latitude * pi / 180);
    for (final MapEntry(:key, :value) in _rings.entries) {
      for (final ring in value) {
        for (final point in ring) {
          final dx = (point[0] - longitude) * xScale;
          final dy = point[1] - latitude;
          final d = dx * dx + dy * dy;
          if (d < best) {
            best = d;
            nearest = key;
          }
        }
      }
    }
    return Country.byCode(nearest);
  }

  /// About 50 km, in degrees of latitude.
  static const _nearEnough = 0.45;

  /// Ray casting: a point is inside when a line from it crosses the
  /// outline an odd number of times.
  static bool _inside(List<List<double>> ring, double x, double y) {
    var inside = false;
    for (var i = 0, j = ring.length - 1; i < ring.length; j = i++) {
      final xi = ring[i][0], yi = ring[i][1];
      final xj = ring[j][0], yj = ring[j][1];
      if ((yi > y) != (yj > y) && x < (xj - xi) * (y - yi) / (yj - yi) + xi) {
        inside = !inside;
      }
    }
    return inside;
  }
}
