/// Settings for talking to Open Food Facts directly (decision D4: no server).
library;

import 'package:flutter/foundation.dart';

class ApiConfig {
  /// Which Open Food Facts site to use. Debug builds use the staging site,
  /// as Open Food Facts asks during development; release builds use
  /// production. Override with `--dart-define=OFF_ENV=prod` or `staging`.
  static const String offEnvironment = String.fromEnvironment(
    'OFF_ENV',
    defaultValue: kReleaseMode ? 'prod' : 'staging',
  );

  static bool get useStaging => offEnvironment != 'prod';

  static String get offBaseUrl => useStaging
      ? 'https://world.openfoodfacts.net'
      : 'https://world.openfoodfacts.org';

  /// The staging site is behind a shared, public login (off / off).
  static Map<String, String> get offStagingAuth =>
      useStaging ? const {'Authorization': 'Basic b2ZmOm9mZg=='} : const {};

  /// Open Food Facts asks every app to identify itself with a name, version
  /// and contact address. EcoBasket is made by A. Creative.
  static const String userAgent = 'EcoBasket/1.0 (admin@acreative.at)';

  /// Product search. Open Food Facts' search service has no staging site,
  /// so search always uses production. It allows 10 searches a minute.
  static const String searchUrl = 'https://search.openfoodfacts.org/search';

  static const Duration timeout = Duration(seconds: 15);
}
