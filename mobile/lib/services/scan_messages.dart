import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:mobile_scanner/mobile_scanner.dart';

import 'open_food_facts_service.dart';

/// What to tell the person when a scan fails. One plain sentence each; no
/// raw error text.
String lookupErrorMessage(Object error) => switch (error) {
      ProductNotFound() => 'This product isn\'t in Open Food Facts yet.',
      NoConnection() =>
        'No internet connection. Check your connection and scan again.',
      TooManyRequests() =>
        'Too many scans in a short time. Wait a minute and try again.',
      _ => 'Something went wrong looking up this product. Please try again.',
    };

/// Message for a camera problem shown in place of the scanner.
String cameraErrorMessage(MobileScannerErrorCode code) => switch (code) {
      MobileScannerErrorCode.permissionDenied => kIsWeb
          ? 'EcoBasket needs the camera to scan barcodes. Allow camera '
              'access for this website in your browser, then reload. '
              'You can also type the barcode with the keyboard button.'
          : 'EcoBasket needs the camera to scan barcodes. '
              'Allow camera access in Settings > EcoBasket.',
      MobileScannerErrorCode.unsupported =>
        'This device can\'t scan barcodes with its camera.',
      _ => 'The camera couldn\'t start. Close and reopen the scanner.',
    };
