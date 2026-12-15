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

  static String supportMail() =>
      Uri(scheme: 'mailto', path: supportEmail, query: 'subject=EcoBasket')
          .toString();
}

/// Opens [url] outside the app. If that fails, says so and shows the address
/// so the person can copy it.
Future<void> openLink(BuildContext context, String url) async {
  final messenger = ScaffoldMessenger.of(context);
  var opened = false;
  try {
    opened =
        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } catch (_) {
    opened = false;
  }
  if (!opened) {
    final shown = url.startsWith('mailto:') ? Links.supportEmail : url;
    messenger.showSnackBar(
      SnackBar(content: Text('Couldn\'t open the link: $shown')),
    );
  }
}
