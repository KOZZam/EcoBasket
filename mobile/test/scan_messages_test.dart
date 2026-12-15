import 'package:ecobasket/services/open_food_facts_service.dart';
import 'package:ecobasket/services/scan_messages.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

void main() {
  test('each lookup failure has its own message, without raw errors', () {
    final messages = {
      const ProductNotFound('1'): 'Open Food Facts',
      const NoConnection(): 'internet',
      const TooManyRequests(): 'Wait a minute',
      const LookupFailed('HTTP 500'): 'try again',
      Exception('boom'): 'try again',
    };
    messages.forEach((error, expected) {
      final text = lookupErrorMessage(error);
      expect(text, contains(expected), reason: '$error');
      expect(text, isNot(contains('Exception')));
      expect(text, isNot(contains('HTTP')));
    });
    expect(
      {for (final e in messages.keys.take(4)) lookupErrorMessage(e)}.length,
      4,
    );
  });

  test('camera permission denied points to Settings', () {
    expect(
      cameraErrorMessage(MobileScannerErrorCode.permissionDenied),
      contains('Settings'),
    );
  });
}
