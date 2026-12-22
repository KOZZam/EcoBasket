/// Counts what people do in EcoBasket, anonymously, with GoatCounter
/// (see web/privacy.html section 3). Only the name of the action is sent:
/// never a barcode, product name, search words or email address.
library;

import 'visit_counter_stub.dart'
    if (dart.library.js_interop) 'visit_counter_web.dart';

/// The actions that are counted. Each shows in the GoatCounter dashboard
/// under its [path], as an event.
enum VisitEvent {
  /// A barcode was looked up in the scanner, by camera or typed.
  scan('scan'),

  /// The scanner's lookup found the product.
  productFound('product-found'),

  /// The scanner's lookup found nothing in Open Food Facts.
  productNotFound('product-not-found'),

  /// "Add to basket" on a product page.
  addToBasket('add-to-basket'),

  /// The basket was saved as a cart ("Finish shopping").
  saveCart('save-cart'),

  /// The first search after opening Search.
  search('search'),

  /// The sorting guide was opened.
  sortingGuide('sorting-guide'),

  /// The Install button was pressed.
  install('install'),

  /// A sign-in code was accepted.
  signIn('sign-in');

  const VisitEvent(this.path);

  /// The fixed name GoatCounter shows.
  final String path;
}

/// Sends one count. Replaced in tests.
typedef CountSender = void Function(String path);

abstract final class VisitCounter {
  /// GoatCounter in the browser; elsewhere, nothing.
  static CountSender send = sendToGoatCounter;

  /// Goes back to GoatCounter after a test replaced [send].
  static void reset() => send = sendToGoatCounter;

  /// Counts [event] once. Never throws: counting must not break the app.
  static void count(VisitEvent event) {
    try {
      send(event.path);
    } catch (_) {
      // Counting is optional.
    }
  }
}
