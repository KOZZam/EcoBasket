# mobile_scanner 5.2.3, patched for EcoBasket

A copy of https://pub.dev/packages/mobile_scanner version 5.2.3 (BSD 3-Clause
licence, see LICENSE), without its example and tests. Two changes, both for
the web version and marked "EcoBasket patch" in the code:

1. `lib/src/web/mobile_scanner_web.dart`: asks the browser for HD video
   (1920 × 1080 ideal) instead of its default, usually 640 × 480.
2. `lib/src/web/zxing/zxing_barcode_reader.dart`: always sets ZXing's
   TRY_HARDER hint, so barcodes seen at an angle are read more often.

To update the package, copy the new version over this folder and apply the
same two changes again.
