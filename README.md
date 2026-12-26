# EcoBasket

A web app by A. Creative, live at <https://ecobasket.acreative.at>. Scan a food
barcode, see the product's Green-Score (A+ to F, from Open Food Facts) and
contents, and keep a basket. In Austria, the product page also says which bin
the packaging goes in. You don't need an account. If you sign in, your
baskets and figures are kept and appear on all your devices.

[PLAN.md](PLAN.md) holds the decisions and the status of each task. EcoBasket is
web only for now. The App Store tasks in the plan are on hold (decision W.5).

## How it works

- The app looks products up directly in the
  [Open Food Facts API v3](https://openfoodfacts.github.io/openfoodfacts-server/api).
  EcoBasket has no server of its own for product data (decision D4).
- The browser stores the basket, saved carts, and scan history on the device,
  through `shared_preferences`.
- Accounts are optional (decision D8). You sign in with a code sent by email,
  without a password. When you are signed in, Supabase (Frankfurt) keeps a copy
  of the basket, saved carts, scan history, and country.
- GoatCounter counts visits to the live site without cookies, and counts
  actions in the app by name only (see "Promoting EcoBasket").
- Product data comes from Open Food Facts under the Open Database License
  (ODbL). The app credits it.

## Run the app

You need Flutter 3.38 or later and Chrome.

```bash
cd mobile
flutter pub get
flutter run -d chrome
```

Debug builds look products up on the Open Food Facts staging site. Release
builds use production. Product search always uses production. To use production
for everything while you develop, run:

```bash
flutter run -d chrome --dart-define=OFF_ENV=prod
```

A build without the Supabase settings has no account option. To turn accounts
on, pass both values:

```bash
flutter run -d chrome \
	--dart-define=SUPABASE_URL=https://YOUR-PROJECT.supabase.co \
	--dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_YOUR-KEY
```

The publishable key is public by design. Never use a secret key
(`sb_secret_` or `service_role`) in the app.
[docs/accounts-setup.md](docs/accounts-setup.md) describes how to set up the
Supabase project.

## Tests

```bash
cd mobile
flutter analyze
flutter test
```

The tests use saved Open Food Facts responses in `mobile/test/fixtures/`, so
they run offline. To check the three test barcodes against the real site, run:

```bash
flutter test test/live_lookup_test.dart --dart-define=LIVE=true
```

## Publish

A push to `project-cleanup` or `main` that changes `mobile/` publishes the live
site. The workflow in `.github/workflows/pages.yml` runs the tests, builds the
web app, and deploys it to GitHub Pages. It reads the Supabase values from the
repository variables `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY`.

## Promoting EcoBasket

GoatCounter (https://ecobasket.goatcounter.com) shows where test users come
from and what they do. It keeps no IP addresses and sets no cookies.

Give each place you share the app its own link with `utm_campaign`. The name
then appears under Campaigns in the dashboard. `utm_source` is optional.

```text
https://ecobasket.acreative.at/?utm_campaign=friends
https://ecobasket.acreative.at/?utm_campaign=linkedin&utm_source=post
https://ecobasket.acreative.at/?utm_campaign=flyer-dec
```

Use short names with lowercase letters and dashes, and never put a name or an
email address in a link. If a campaign does not show up, check the "Campaign
parameters" setting in the GoatCounter site settings.

The app also counts these actions as events, by name only, never with a
barcode, product name, search words, or email address:

| Event | When |
| --- | --- |
| `scan` | A barcode is looked up in the scanner, by camera or typed |
| `product-found` | The scanner found the product |
| `product-not-found` | The product isn't in Open Food Facts |
| `add-to-basket` | "Add to basket" on a product page |
| `save-cart` | The basket is saved as a cart |
| `search` | The first search after opening Search |
| `sorting-guide` | The sorting guide opens |
| `install` | The Install button is pressed |
| `sign-in` | A sign-in code is accepted |

Read them as a funnel: visits, then `scan`, `product-found`, `add-to-basket`,
`save-cart`. The code is in `mobile/lib/services/visit_counter.dart`.
GoatCounter sends nothing from `localhost`.

### Search engines and AI assistants

The app draws its text on a canvas, which crawlers can't read. These files in
`mobile/web/` hold the readable text:

| File | Purpose |
| --- | --- |
| `index.html` | Title, description, structured data, and plain text for browsers without JavaScript |
| `about.html` | What EcoBasket does, the Green-Score, questions and answers |
| `food-carbon-footprint.html` | Guide to the personal carbon footprint of food, with sources |
| `robots.txt`, `sitemap.xml`, `llms.txt` | Which pages to read, and a short summary |

When a feature changes, update `about.html` and `llms.txt` too. The privacy
policy and Impressum stay out of search results (`noindex`).
`mobile/test/web_pages_test.dart` checks the pages.

## Project layout

```
mobile/                  Flutter app
  lib/config/            Open Food Facts and account settings
  lib/models/            Product, Green-Score, basket, saved carts, countries
  lib/services/          Open Food Facts lookup, storage, accounts, location, install
  lib/screens/           Home, scanner, search, product, basket, carts, history, settings, sign-in
  lib/widgets/           Shared parts such as the score badge
  assets/                Fonts, icons, artwork, country borders
  test/                  Unit and widget tests
  third_party/           Patched copy of mobile_scanner
  web/                   Web page, icons, privacy policy, Impressum
supabase/                Database tables, access rules, email templates
docs/                    Account setup guide and legal drafts
PLAN.md                  Decisions and task status
```

The app no longer uses the Flask server (`app/`, `database/`, `migrations/`,
`run.py`, `requirements.txt`). Its files stay in the repo until they are
removed.

## Contact

A. Creative, admin@acreative.at
