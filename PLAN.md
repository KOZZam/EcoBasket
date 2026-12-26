# EcoBasket: plan to App Store launch

Written 15 December 2026, from a review of the local `project-cleanup` branch (last commit 5 August 2026).

**Publisher:** A. Creative (Anastasiia Kozlova), admin@acreative.at, +43 660 664 6506. Use this for the support link, privacy policy and App Store Connect contact.

**Goal:** a person scans a food barcode, sees the product's A–E environmental score and contents, and keeps a basket. No account needed.

## How to use this file

- Work through the phases in order. Do one task at a time, and commit after each one with its ID, for example `1.2 Show score on product page`.
- Tick a task `[x]` only after its **Check** passes. If it fails or is blocked, leave it open and add a short note below it.
- Tasks marked **(You)** need Anastasiia: an account, a payment, a decision or a real iPhone.
- Ask before pushing, deleting files, or changing anything in App Store Connect.

## Decisions

| ID | Decision | Status |
|---|---|---|
| D1 | No login or accounts in version 1 | Replaced by D8, 18 Dec 2026 |
| D2 | Show an A–E score, not kg CO₂ | Decided |
| D3 | UI follows the "MVP 3" screens in [Figma](https://www.figma.com/design/0B6RC0VTFn7Oaeii88aSnZ/App?node-id=0-1) | Decided |
| D4 | Drop the Flask server; the app asks Open Food Facts directly | Decided 15 Dec 2026 |
| D5 | Call the score "Green-Score", not "Eco-Score" | Decided 15 Dec 2026 |
| D6 | Where Figma shows g CO₂e, show the A–E score instead | Decided 15 Dec 2026 |
| D7 | Navigation bar: flat bar with Search (not the raised scan button) | Decided 15 Dec 2026 |
| D8 | Optional accounts with Supabase (EU, Frankfurt), sign-in by emailed code, no passwords | Decided 18 Dec 2026 |

**Why D4.** Without accounts, the server's only job is to pass on Open Food Facts data.
Open Food Facts allows 15 product lookups a minute per IP address. Through our server, all users would share that limit. When the app asks directly, the limit applies per user. It also means no hosting cost and nothing to keep running during Apple's review.
*If you keep Flask, do the tasks in "Only if Flask stays" at the end of this file before phase 1.*

**Why D8.** The Home screen shows choices this month, this year and since the start. In the browser alone those figures are lost when Safari clears site data or the person changes phone, so they need to be kept in an account. The app still works without one.

**Why D5.** Open Food Facts renamed Eco-Score to Green-Score at the end of 2024, after a complaint that "eco" could be confused with organic. The A–E idea is unchanged.

## Web app test (added 15 December 2026)

Thought experiment: launch as a web app at a subdomain of acreative.at instead of, or before, the App Store. Same Flutter code; Phases 5 and 6 would mostly be replaced by hosting, a home-screen icon and an Impressum.

- [x] **W.1 Make the web build work.** Done 15 Dec 2026: Open Food Facts accepts browser requests (CORS) and the `X-User-Agent` header; product photos load; the basket survives a reload. Added "Type barcode" in the scanner, and a browser-specific camera message. Rendering engine served from our own site (`--no-web-resources-cdn`); offline cache off for testing (`--pwa-strategy=none`). Temporary icon from the MVP 3 logo.
- [ ] **W.2 Host the test** at ecobasket.acreative.at (You approve the host; you add the DNS record at GoDaddy, where acreative.at's DNS is).
- [ ] **W.3 Test on a real iPhone in Safari (You):** camera permission, scanning speed, Add to Home Screen, data kept after a few days.
- [ ] **W.4 Before a real launch:** bundle Poppins and Chewy (the build fetches Roboto from fonts.gstatic.com), self-host the scanner's ZXing script (now from unpkg.com), add an Impressum, update the privacy policy for a website, and ask people to add it to the Home Screen (Safari deletes site data after 7 days without a visit otherwise).
  - 16 December 2026: Poppins and Chewy are bundled (3.1), and the ZXing script is served from `web/vendor/zxing` (version 0.19.1, MIT, checked against npm's published hash). Still open: Impressum, privacy policy for a website, Home Screen hint. The build can still fetch a fallback font from fonts.gstatic.com for characters our fonts lack.
- [x] **W.5 Decide: web first, App Store, or both (You).**
  - 16 December 2026: web only for now. The App Store tasks below (0.2, 0.6, 0.7, 5.1–5.4, 5.6, 5.8, 6.x) are on hold and not needed for the web version.
- [x] **W.6 Count visitors** with GoatCounter (no cookies, no IP addresses kept), dashboard at https://ecobasket.goatcounter.com. Privacy policy updated 20 Dec 2026.
  - Check: the script loads on the built site and skips localhost. Passed 20 Dec 2026.
- [x] **W.7 Install instructions:** a card on Home (phones, until "Not now") and "Use it like an app" in Settings, with the steps for this device: iPhone/iPad Safari or other browsers, Android, Chrome/Edge on a computer, Safari on a Mac (Add to Dock). One-tap Install button where Chrome or Edge offers it. Hidden once opened as an installed app, and in desktop Firefox. Covers the Home Screen hint of W.4.
  - Check: `flutter test` (install_test.dart), and the card and steps seen in the browser preview at phone size. Passed 20 Dec 2026. Still to see on a real iPhone and Android phone, including whether Android Chrome shows the one-tap button.

- [x] **W.8 Which bin in Austria:** the product page names the bin for each packaging part and warns about cartons that look like paper. The sorting guide opens from the product page and from Settings. Rules from oesterreich.gv.at and the city of Vienna, read 20 Dec 2026. Live since 20 Dec 2026.
- [x] **W.9 Home in the middle of the menu:** Search, Scan, Home, My carts, Settings. This differs from the Figma order.
- [x] **W.10 Search while typing:** food words from a list in the app complete the typing at once, and products appear after a half-second pause. Unfinished words and German names are found, and products from the chosen country come first. Typing uses at most 6 of the 10 searches a minute that Open Food Facts allows. Live since 20 Dec 2026.
- [ ] **W.11 Safer accounts:** people sign in with a code only, never through a link. Signing out keeps unsaved changes unless the person chooses to lose them, works without a connection, and leaves nothing for the next person.
- [ ] **W.12 About the project:** a collapsible section in Settings and beside the app on a computer, naming both creators with their LinkedIn pages and the contact email.
- [ ] **W.13 Count actions for test users:** GoatCounter counts nine actions by name only (`scan`, `product-found`, `product-not-found`, `add-to-basket`, `save-cart`, `search`, `sorting-guide`, `install`, `sign-in`), never a barcode, product, search words or email. Campaign links with `?utm_campaign=` need no change to the script (GoatCounter help, read 22 Dec 2026). README has "Promoting EcoBasket"; privacy policy section 3 updated 22 Dec 2026 (adviser to review).
  - Check: `flutter test` (visit_counter_test.dart), and in the built site with GoatCounter stubbed, eight of the nine events reached `window.goatcounter.count` (sign-in by test only); nothing breaks without GoatCounter. Passed 22 Dec 2026. Still to see: the events in the dashboard after publishing (You approve the publish).
  - 22 December 2026: Home now says what a good choice is: a Green-Score of A+, A or B, with products that are not rated left out of the share. Check: `flutter test` (widget_test.dart), and both texts seen at phone size.
- [x] **W.14 Account sync that combines devices:** each basket item, scan, saved cart and the country is its own row in the account (`supabase/sync-v2.sql`, table `sync_entries`). Two devices combine their changes, deletions stay deleted, failed uploads retry by themselves, full browser storage is reported, and early in each new year past carts and scans become one total per year with the Home figures unchanged. Built and reviewed with the factory (`.factory/sync-fixes/`, two review rounds). Accepted risks: three rare cases of Clear my data while another device saves at the same moment.
  - Check: `flutter test` (sync_test.dart, sync_server_test.dart, account_test.dart, web_numbers_test.dart), the SQL on PGlite, and on 23 Dec 2026 the built site against the live database with the admin account: existing cart carried over, two windows combined their changes, a deletion stayed. That check found that sync failed in the browser only (`1 << 32` is 0 in JavaScript); fixed and rechecked. Database script run by you on 23 Dec 2026. Privacy policy section 3 updated 23 Dec 2026 (adviser to review).
- [x] **W.15 Use less battery while scanning:** the barcode reader rests 200 ms after a frame without a barcode (it retried at once before), and the camera turns off under the product page and while the app is hidden, then on again when you come back. Patch in `mobile/third_party/mobile_scanner` (see its `ECOBASKET_PATCH.md`), camera handling in `scanner_screen.dart`.
  - Check: `flutter test` (scanner_power_test.dart). With a fake HD camera in the browser: 18 tries a second at 92% busy before, about 4 tries a second at 26% busy after, and none under the product page. Phone test by you on 23 Dec 2026: scanning quick, camera works.
- [x] **W.16 Buttons work in the home-screen app:** on iPhone, the app added to the home screen read taps away from the buttons, because a see-through status bar gave the page a shorter area than the screen. The status bar is now a normal bar, and the page can't stay scrolled after the keyboard closes (`mobile/web/index.html`).
  - Check: phone test by you on 23 Dec 2026 with a newly added home-screen icon: buttons respond. Old icons keep the bug until removed and added again.
- [ ] **W.17 Be found in search and by AI assistants:** `noindex` removed from the app page, new pages `about.html` and `food-carbon-footprint.html`, titles, descriptions, structured data, `robots.txt`, `sitemap.xml` and `llms.txt`. The pages say that EcoBasket shows a grade, not kg CO₂ (D2). Publishing this ends the hidden test phase (You approve).
  - Check: `flutter test` (web_pages_test.dart). After publishing (You): add the site to Google Search Console and Bing Webmaster Tools and send them the sitemap.

## Phase 0: Prepare

- [x] **0.1 Back up the work (You approve the push).** Pushed 15 Dec 2026; GitHub matches the Mac. Two commits on `project-cleanup` exist only on the Mac.
  Check: GitHub shows the same latest commit as the Mac.
- [ ] **0.2 Free up disk space (You).** The Mac was too full to start a 17 GB workspace on 15 December, and Xcode and iPhone builds need space too.
  Check: `flutter doctor` reports no problems for iOS.
- [x] **0.3 Export the Figma artwork (You)** into a `design/` folder: each MVP 3 screen as PNG at 2x, plus the logo, basket, clouds, fruit and menu icons as SVG.
  The Figma plan is Starter, and its limit on Claude's Figma calls was reached during this review. With the exports, the work doesn't stop when that happens again.
  15 Dec 2026: exported as SVG; copied to `design/MVP3/` with PNG renders. `design/` is git-ignored because the repo is public and the profile and sign-up screens contain personal data. Fonts: Chewy (headings) and Poppins (text). Fruit icons are Twemoji (CC-BY 4.0: needs a credit in the app).
- [x] **0.4 Confirm the screen map (You).** See "Screen map" below. Accepted as proposed, 15 Dec 2026.
- [x] **0.5 Confirm D4 to D7 (You).** All confirmed 15 Dec 2026.
- [ ] **0.6 Start the Apple Developer Program enrolment (You).** It is needed for TestFlight and can take time to approve.
- [ ] **0.7 Get the current app running** in the iPhone simulator, before changing anything.
  `pubspec.yaml` lists `assets/images/` and `assets/icons/`, but `mobile/` has no `assets` folder. Create it or remove the lines.
  Check: the app opens in the simulator. Note any build errors here.
  15 Dec 2026: created `mobile/assets/images/` and `mobile/assets/icons/` (kept for the Figma artwork). `flutter analyze` finds no errors in `lib/`, and `flutter build web` compiles. **Blocked on 0.2:** Xcode isn't installed (only the command-line tools) and the disk has 3.8 GB free; Xcode needs about 40 GB. After installing it, run `sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer` and `sudo xcodebuild -runFirstLaunch`.

### Screen map

Figma's MVP 3 is built around g CO₂e, which D2 drops, and some screens need an account, which D1 drops. The last column is a proposal.

| Figma screen | Flutter file | Version 1 |
|---|---|---|
| 1 Loading | none | Build |
| 1.1 Video intro | none | Leave out |
| 2 Login, 11 Sign up, 12 Edit profile | `login_screen.dart` | Leave out (D1) |
| 3 Home, "Your foodprint" clouds | `home_screen.dart` | Keep the clouds. Replace avoided kg with the share of A and B choices this month, this year and since joining |
| 4 Scanner | `scanner_screen.dart` | Build |
| 4.2 Search | none ("coming soon") | Build |
| 5 Product overview | `product_detail_screen.dart` | Build with the score badge instead of "86 g CO2e". See 3.4 |
| 5.1 Nothing found | none | Build, but change "Our team is notified": nobody would be. Link to adding the product on Open Food Facts |
| 5.2 Product with weight | none | Leave out. Weight only mattered for CO₂, and loose produce has no product barcode |
| 6 Added to basket | none | Build, showing the score instead of "17 g CO2e" |
| 7 Cart | `cart_screen.dart` | Build, with a score on each item |
| 8 Saved cart, "Splendid!" | none | Build, with the basket's A–E result |
| 9 My carts | none | Build, from carts saved on the phone |
| 10 My profile & settings | `profile_screen.dart` | Settings, support and privacy policy only |

## Phase 1: Scanning and the A–E score

Fixes two findings: scanning fails for every product, and imported products show "0.00 kg CO₂".

- [x] **1.1 Look up products directly in Open Food Facts** from `mobile/lib/services/`.
  Use API v3, which Open Food Facts recommends (the Python code uses v2, now deprecated). Send a User-Agent in the form `EcoBasket/1.0 (contact email)`. Request only the fields the app uses, and test against their staging site.
  Carry over the name-language order from `get_product_name` in `app/services.py`.
  Check: 3017620422003 (Nutella), 9009700314135 (mineral water) and 4099200020136 (Schafkäse) return a name and brand.
  Done 15 Dec 2026 in `services/open_food_facts_service.dart`; passes on staging and production (`flutter test test/live_lookup_test.dart --dart-define=LIVE=true`). Debug builds use staging, release builds use production. Staging has older data (Nutella is E there, F on production) and was slow once. The User-Agent is `EcoBasket/1.0 (admin@acreative.at)`.
- [x] **1.2 Replace emissions with the score in the product model.** Remove `productEmissions`; add score grade, Nutri-Score, image and ingredients. Confirm the exact v3 field names against a real response first. The old code read `ecoscore_grade`.
  Check: unit tests cover a full response and one with missing fields.
  Done 15 Dec 2026. v3 still fills only `ecoscore_grade` / `ecoscore_score` for these products (`environmental_score_*` comes back empty), so the model reads the newer fields first and falls back to the old ones. Unit tests use saved production responses in `mobile/test/fixtures/`.
- [x] **1.3 Handle every score value.** The official method also has A+ and F. Show A+ as A and F as E, or show them as they are: choose once and write it here. Mineral water, spring water and soft drinks are not scored, so show "Not rated", never an E or a zero.
  Check: unit tests for A+, A–E, F, not applicable, unknown and missing.
  **Chosen: show A+ and F as they are**, so the app matches the Open Food Facts page it links to (Nutella is F there). The badge needs 7 letters plus "Not rated". `isGoodChoice` counts A+, A and B. In `models/green_score.dart`.
- [x] **1.4 Remove kg CO₂ everywhere:** product page, basket, home and profile.
  Check: searching `mobile/lib` for `CO₂` and `emissions` finds nothing.
  15 Dec 2026: removed from the product model, product page and basket items. Still left: basket total, home and profile, which read kg from the server; they go with phase 2 (2.1–2.3).
  Done 15 Dec 2026: the basket total, Home and Settings no longer show kg; `grep` finds no `CO₂` or `emissions` in `mobile/lib`.
- [x] **1.5 Give clear scan messages** for: product not found, no internet, too many requests, camera permission denied. Today every failure says "Product not found" plus raw error text.
  Check: each case seen in the simulator or a test.
  Done 15 Dec 2026 in `services/scan_messages.dart`, covered by `test/scan_messages_test.dart`. The camera message shows through the scanner's `errorBuilder`; look at it on screen once the simulator runs (0.7).
- [x] **1.6 Credit Open Food Facts** with a link wherever its data appears. Its licence (ODbL) requires attribution. It also requires sharing alike, so don't mix in product data from other sources.
  Done 15 Dec 2026: "Data from Open Food Facts (ODbL)" on the product page links to the product's own page; Settings credits Open Food Facts and links to how the Green-Score works. Uses `url_launcher`.

## Phase 2: Remove login and keep data on the phone

Fixes the unprotected accounts. It also removes Apple's account deletion requirement, which applies only to apps with sign-up.

- [x] **2.1 Store the basket, finished carts and scan history on the phone.** The basket and history are tied to a user ID on the server today.
  Check: all three survive closing and reopening the app.
  Done 15 Dec 2026 in `services/basket_store.dart` (SharedPreferences). `test/basket_test.dart` reopens the store and checks all three are still there.
- [x] **2.2 Remove login.** Delete `login_screen.dart`, `auth_service.dart`, `models/user.dart` and `AuthWrapper`. Remove user IDs from the scanner, product, basket, home and profile screens.
  Check: a fresh install opens on Home, and `flutter analyze` is clean.
  Done 15 Dec 2026. Also deleted `api_service.dart` and `models/cart.dart`, which only talked to the Flask server (D4). The Flask code (`app/`, `run.py` and so on) is still in the repo: ask before removing it. `test/widget_test.dart` checks a fresh install opens on Home.
- [x] **2.3 Replace "emissions avoided".** The old logic was backwards: the plastic product earned 1.3 kg and the eco one earned 0. It also can't work without kg values.
  Proposed: show how the basket splits across A–E, and the share rated A or B. Leave out "Not rated" items and say how many there are.
  Check: a test where swapping a D product for an A product improves the result.
  Done 15 Dec 2026: the basket, saved carts and Home show the split across grades and the share rated A+, A or B; not rated items are counted apart. Home shows this month, this year and since the first saved cart.
- [x] **2.4 Add "Clear my data"** to remove the basket and history from the phone.
  Done 15 Dec 2026 in Settings, with a confirmation step. Covered by a widget test.

## Phase 3: New UI from Figma

- [x] **3.1 Set up the theme** in one Flutter file. Figma defines dark blue `#0C1739`, green `#C9D522`, red `#FF5117` and white `#FFFFFF`. Read the two fonts and the light blue from Figma, and check that the font licences allow use in an app.
  Check: no colour codes left inside screen files.
  15 Dec 2026: colours, Chewy and Poppins (bundled, Apache 2.0 / OFL) in lib/theme/app_theme.dart. Check passed: screens use AppColors names only.
- [x] **3.2 Build the shared parts:** score badge (A–E and Not rated), product card, buttons, navigation bar (D7), basket counter, empty and error states. The badge must show the letter, not only a colour. Light green text on white, as in the cart design, is hard to read: use dark blue for text.
  15 Dec 2026: lime navigation bar with the five Figma icons, basket counter, score badge (letter always shown: lime A+–B, blue C, orange D–F, grey not rated), product card, empty states. Text is navy, not lime.
- [x] **3.3 Scanner and "Nothing found" screens** (Figma 4, 5.1). Scanning is automatic, so decide whether the round shutter button stays.
  15 Dec 2026: no shutter button (scanning is automatic); keyboard and light buttons instead. The "Oops" card closes itself after 5 seconds and links to adding the product.
- [x] **3.4 Product page** (Figma 5), with the real product photo.
  - [x] Score badge and a "?" that explains it, in place of the g CO₂e value and "Ok choice"
  - [x] Benefits and Concerns. Figma has placeholder text. Use facts from Open Food Facts, such as labels, packaging and Nutri-Score, and hide the box when there are none
  - [x] "Footprint details" in g CO₂e: remove, or replace with what raised or lowered the score, if the API provides it
  - [x] Alternatives. Today they exist only for 4 sample pairs. Suggest products from the same category with a better score, or hide the section. Don't say "near you": the app doesn't know what shops stock
  15 Dec 2026: Benefits/Concerns from labels, Nutri-Score and packaging, hidden when empty. Footprint table and alternatives left out (no honest data).
- [x] **3.5 Added to basket** (Figma 6)
  15 Dec 2026: shows the score and verdict, SEE CART and SCAN MORE.
- [x] **3.6 Cart, saved cart and My carts** (Figma 7, 8, 9). The shop name ("at Billa am Naschmarkt") would be typed by the user, not detected.
  15 Dec 2026: FINISH SHOPPING asks for the shop, then "Splendid!" with the share of A/B choices (heading softens when the share is low). Fruit illustration cropped from the Figma export: please confirm its licence.
- [x] **3.7 Home screen** (Figma 3)
  15 Dec 2026: sky and clouds show the share of A/B choices since you started, this year, this month.
- [x] **3.8 Search** (Figma 4.2). Open Food Facts allows 10 searches a minute, so search on submit, not on every letter.
  15 Dec 2026: uses search.openfoodfacts.org (the old search.pl often returns 503). Searches on submit only. Results open the full product.
- [ ] **3.9 Settings and loading screens** (Figma 10, 1), and remove every "coming soon" message. Apple expects placeholder content to be gone.
  Covers Settings, Help & Support with a working contact, and Scan History, which Figma doesn't show: add it or drop it.
  15 Dec 2026: Settings restyled (Support, About the score, Your data, Clear my data); web loading screen shows the logo. Still open: the privacy policy link (after 5.7 is published) and the iPhone launch screen (needs Xcode).
  15 Dec 2026, ahead of the redesign: no "coming soon" left. Settings has a working contact (admin@acreative.at). Scan History is built as a plain list (Home > Scan history); drop it if you'd rather not have it. Search was removed from Home until 3.8 builds it.
- [ ] **3.10 Compare with Figma.** Put a simulator screenshot next to each Figma screen and fix the differences. Also check the smallest supported iPhone, large text and VoiceOver labels.
  - 16 December 2026: `test/accessibility_test.dart` passes. It opens every main screen on a 320-point phone, with text at 200 % and in a desktop window, and checks Flutter's guidelines for labelled buttons, 44-point tap targets and text contrast. Fixed: headers and the nav bar that overflowed, the basket counter tap target, and product rows that now grow with large text. The desktop version shows the app as a centred column with an introduction beside it. Still open: your approval of the screens.
  Check: Anastasiia approves each screen.

## Phase 4: Quality

- [x] **4.1 Fix the test suite.** `widget_test.dart` uses `MyApp`, but the app class is `EcoBasketApp`, so it can't compile. The scripts in `compl_tests/` only print results and are ignored by git.
  Check: `flutter test` passes, covering score, basket and lookup.
  Done 15 Dec 2026: `flutter test` passes (42 tests, plus 3 live tests skipped unless `--dart-define=LIVE=true`). `compl_tests/` is untouched.
- [x] **4.2 Remove unused packages.** `dio`, `uuid` and `flutter_svg` are not imported today. Check again after phase 3.
  - 16 December 2026: `dio` and `uuid` were removed earlier; `flutter_svg` is now used for the Figma artwork.
  15 Dec 2026: removed `dio` and `uuid`. Kept `flutter_svg` for the Figma SVG artwork; remove it if phase 3 doesn't use it.
- [x] **4.3 Update the README.** It describes the Flask setup and the wrong port (5000; the code uses 5001).
  Done 15 Dec 2026: README, `mobile/README.md` and `mobile/SETUP.md` describe the app without Flask.
- [ ] **4.4 Test on a real iPhone (You).** Scan at least 20 products from an Austrian supermarket. Record how many were found and how many had a score.
  Check: no crashes. If few products have a score, revisit D2 before launch.

## Phase 5: App Store setup

- [ ] **5.1 Choose the final app ID (You).** It is still `com.example.ecobasket`. It can't be changed after the first upload.
- [ ] **5.2 Set the signing team (You).** None is set in the Xcode project.
- [ ] **5.3 Replace the default Flutter icon** and launch screen.
- [ ] **5.4 iPhone only, or iPad too?** The project currently supports both, which means iPad testing and screenshots. Recommended: iPhone only for version 1.
- [x] **5.5 Remove the photo library permission** from `Info.plist`, unless a feature needs it. Removed 15 Dec 2026; only the camera permission is left.
- [ ] **5.6 Build with a current Xcode.** Apple requires Xcode 26 or later now. From April 2027 it requires the iOS 27 SDK and iOS 15 as the minimum version; the project is set to iOS 13. Recommended: move to iOS 15 now.
  15 Dec 2026: minimum raised to iOS 15 in the Xcode project, `Podfile` and `AppFrameworkInfo.plist`. Still to do: build with Xcode 26 once it's installed (0.2).
- [x] **5.7 Write and publish a privacy policy (You approve).** Cover the camera, data kept on the phone, and barcodes sent to Open Food Facts. Link it in the app and in App Store Connect.
  - 16 December 2026: rewritten for the website and published with the Impressum as `web/privacy.html` and `web/impressum.html`, in EcoBasket style. Linked from Settings › Legal and the desktop footer, next to "made by A.". Still to do: the adviser's check (5.9), and updating the Impressum when A. Creative is registered.
  15 Dec 2026: draft in `docs/privacy-policy.md`, revised to follow the structure of the Open Food Facts policy (summary, table of processing, security, rights, complaints, version history). Address, email provider (Google) and 3-year retention for support emails filled in. Still needed: review (ideally with the adviser from 5.9), where to publish it (for example acreative.at), and the date. Publish it before the first outside TestFlight build (6.1), since App Store Connect asks for the link. Then I'll link it in Settings.
- [ ] **5.8 Fill in Apple's privacy details** and check whether a privacy manifest is needed for the packages used.
  Found 15 Dec 2026: `mobile_scanner` 5.2.3 uses Google ML Kit on iOS, which sends usage data to Google. Version 7 uses Apple's Vision framework instead. Upgrading keeps Google out of the privacy policy and Apple's privacy details; the policy draft assumes it.
- [ ] **5.9 Check EU rules on sustainability labels (You, with a qualified adviser).** Directive (EU) 2024/825 has applied since 27 September 2026 and restricts labels not based on a certification scheme or a public authority. Whether it covers an independent app showing Green-Score needs a legal answer. Explain in the app where the score comes from either way.
- [ ] **5.10 Prepare the store page:** name, subtitle, description, keywords, category, age rating, support link and screenshots from the final UI.

## Phase 6: TestFlight and launch

- [ ] **6.1 Upload the first TestFlight build (You approve).**
- [ ] **6.2 Test with 5–10 people (You)** for about a week. Log the problems here.
- [ ] **6.3 Fix what they find,** then upload the final build.
- [ ] **6.4 Submit for review (You approve).** Give the reviewer two or three barcodes to scan and say that no login is needed.
- [ ] **6.5 Release,** then watch crashes and reviews in the first week.

## Only if Flask stays (D4 = keep)

Not needed: D4 dropped the Flask server, so these tasks will not be done. The old code (`app/`, `run.py` and the files that go with it) is still in the repo until you agree to delete it.

- [ ] **F.1 Fix the scan routes.** `app/routes.py` (two places) imports `app.product_service`, which the last commit deleted. Use `ProductService.import_from_open_food_facts` instead.
- [ ] **F.2 Update the local database.** It lacks `image_url`, `nutriscore`, `ecoscore` and `ecoscore_score`, so every product query fails. Back up `data/ecobasket.db` first. Review the migration before running it: it was auto-generated and drops constraints that have no name, which may fail.
- [ ] **F.3 Return the score fields** from `Product.to_dict()`. They are saved but never sent to the app.
- [ ] **F.4 Add `requests` to `requirements.txt`,** and a timeout to the Open Food Facts call.
- [ ] **F.5 Remove the user routes,** which let anyone read or edit any user. Move `SECRET_KEY` to an environment variable and limit CORS.
- [ ] **F.6 Remove the debug printing** of full product data in `open_food_facts.py` and `services.py`.
- [ ] **F.7 Host it** with HTTPS, PostgreSQL and a production server, and replace `localhost` in `api_config.dart`.
- [ ] **F.8 Solve the shared lookup limit** of 15 a minute, for example by saving products after the first lookup.

## Accounts (D8, added 18 December 2026)

- [x] **A.1 Sign-in and sync in the app.** Settings › Your account, "Sign in to keep your figures" on Home, sign-in screen with an emailed code, sync of basket, saved carts, scan history and country, Sign out, Delete my account. Database layout and row level security in `supabase/schema.sql`. Without Supabase settings in the build the app works as before.
  - Check: `flutter test` (account_test.dart with a fake server). Passed 18 Dec 2026. Not yet tried against a real Supabase project (A.2).
- [x] **A.2 Set up the Supabase project (You, with help):** follow `docs/accounts-setup.md`: project in Frankfurt, run the schema, email template with the code, own SMTP sender, sign the DPA, add the URL and publishable key to GitHub.
  - Note 20 Dec 2026: project, schema, grants, branded templates and Gmail sender done and working. GitHub variables added and live, Site URL set, DPA signed.
  - Check: sign-in emails arrive branded, accounts work on ecobasket.acreative.at. Passed 20 Dec 2026.
- [x] **A.3 Test on the iPhone:** sign up, sign in on a second device, delete a cart on one and see it go on the other, Delete my account.
  - Check: tested on iPhone and laptop against the real Supabase project, all steps passed. 20 Dec 2026.
- [ ] **A.4 Privacy policy:** updated 18 Dec 2026 for accounts (Supabase, Frankfurt, SCCs, Gmail as sender). Ask the adviser to check it before accounts go live.
  - Note 20 Dec 2026: accounts went live before the adviser check, by choice. Still to be checked when there's a chance.

## Later, not in version 1

kg CO₂ values, Android release, non-food products.

## Sources

- Design: https://www.figma.com/design/0B6RC0VTFn7Oaeii88aSnZ/App (read 15 December 2026; screens 1, 1.1, 2, 5.1, 11 and 12 were read as text only)
- Code: local `EcoBasket App Git Folder` and https://github.com/KOZZam/EcoBasket
- Open Food Facts API limits and versions: https://openfoodfacts.github.io/openfoodfacts-server/api
- Green-Score name: https://world.openfoodfacts.org/green-score
- Green-Score grades and exclusions: https://world.openfoodfacts.org/green-score-methodology
- Open Food Facts licence: https://support.openfoodfacts.org/help/en-gb/12-api-data-reuse/94-are-there-conditions-to-use-the-api
- Apple review rules: https://developer.apple.com/app-store/review/guidelines/
- Apple build requirements: https://developer.apple.com/support/upcoming-requirements/ and https://developer.apple.com/app-store/submitting/
- EU directive: https://transition-pathways.europa.eu/legislation/directive-eu-2024825-empowering-consumer-green-transition
