# EcoBasket

An iPhone app by A. Creative. Scan a food barcode, see the product's
Green-Score (A+ to F, from Open Food Facts) and contents, and keep a basket.
No account needed: everything stays on the phone.

The launch plan, decisions and task status are in [PLAN.md](PLAN.md).

## How it works

- The app looks products up directly in the
  [Open Food Facts API v3](https://openfoodfacts.github.io/openfoodfacts-server/api).
  There is no EcoBasket server (decision D4).
- The basket, saved carts and scan history are stored on the phone with
  `shared_preferences`.
- Product data comes from Open Food Facts under the Open Database License
  (ODbL). The app credits it wherever the data appears.

## Run the app

Needs Flutter 3.38 or later and, for iOS, a full Xcode install.

```bash
cd mobile
flutter pub get
flutter run
```

Debug builds use the Open Food Facts staging site; release builds use
production. To use production while developing:

```bash
flutter run --dart-define=OFF_ENV=prod
```

## Tests

```bash
cd mobile
flutter test
```

The tests use saved Open Food Facts responses in `mobile/test/fixtures/`, so
they run offline. To check the three test barcodes against the real site:

```bash
flutter test test/live_lookup_test.dart --dart-define=LIVE=true
```

## Project layout

```
mobile/                  Flutter app
  lib/config/            Open Food Facts address, User-Agent, timeout
  lib/models/            Product, Green-Score, basket and saved carts
  lib/services/          Open Food Facts lookup, on-phone storage, links
  lib/screens/           Home, scanner, product, basket, carts, history, settings
  lib/widgets/           Shared parts such as the score badge
  test/                  Unit and widget tests
PLAN.md                  Plan to App Store launch
```

The Flask server (`app/`, `database/`, `migrations/`, `run.py`,
`requirements.txt`) is no longer used by the app and is kept only until it is
removed.

## Contact

A. Creative, admin@acreative.at
