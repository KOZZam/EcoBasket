import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Addresses the app links to.
class Links {
  static const supportEmail = 'admin@acreative.at';
  static const openFoodFacts = 'https://world.openfoodfacts.org';
  static const greenScoreInfo = 'https://world.openfoodfacts.org/green-score';
  static const openFoodFactsLicence =
      'https://world.openfoodfacts.org/terms-of-use';

  /// The product's own page, where its data comes from.
  static String product(String barcode) =>
      '$openFoodFacts/product/${Uri.encodeComponent(barcode)}';

  /// Where anyone can add a missing product to Open Food Facts.
  static String addProduct(String barcode) =>
      '$openFoodFacts/cgi/product.pl?type=add&code=${Uri.encodeComponent(barcode)}';

  /// The official sorting rules behind Disposal (read 20 Dec 2026). The first
  /// links to the pages for metal, glass, and paper. Only Vienna names coffee
  /// cups and the tear test.
  static const sortingRulesAustria =
      'https://www.oesterreich.gv.at/de/themen/bauen_und_wohnen/abfall/verpackungen';
  static const sortingRulesVienna =
      'https://www.wien.gv.at/umwelt/plastikflaschen-verpackung-muelltrennung';

  /// The website of A. Creative, who made EcoBasket.
  static const creator = 'https://www.acreative.at';

  /// The creators of EcoBasket, linked from "About the project".
  static const anastasiiaKozlova =
      'https://www.linkedin.com/in/kozlovaanastasiia/';
  static const bilyanaYordanova =
      'https://www.linkedin.com/in/bilyana-y-781a6228a/';

  /// Where the web app is published (task W.2).
  static const site = 'https://ecobasket.acreative.at/';

  /// The text pages in web/, next to the app on the same site.
  static String about() => _sitePage('about.html');
  static String privacyPolicy() => _sitePage('privacy.html');
  static String impressum() => _sitePage('impressum.html');

  static String _sitePage(String page) =>
      (kIsWeb ? Uri.base : Uri.parse(site)).resolve(page).toString();

  static String supportMail() =>
      Uri(scheme: 'mailto', path: supportEmail, query: 'subject=EcoBasket')
          .toString();
}

/// Opens [url] outside the app. If that fails, says so and shows the address
/// so the person can copy it.
///
/// With [sameTab], a page of our own site opens in place of the app on the
/// web, so the person comes back with its "Back to EcoBasket" link.
Future<void> openLink(BuildContext context, String url,
    {bool sameTab = false}) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  var opened = false;
  try {
    opened = sameTab && kIsWeb
        ? await launchUrl(Uri.parse(url), webOnlyWindowName: '_self')
        : await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } catch (_) {
    opened = false;
  }
  if (!opened) {
    final shown = url.startsWith('mailto:') ? Links.supportEmail : url;
    messenger?.showSnackBar(
      SnackBar(content: Text('Couldn\'t open the link: $shown')),
    );
  }
}
