import 'dart:io';

import 'package:ecobasket/models/country.dart';
import 'package:ecobasket/screens/product_detail_screen.dart';
import 'package:ecobasket/screens/scanner_screen.dart';
import 'package:ecobasket/services/account_service.dart';
import 'package:ecobasket/services/basket_store.dart';
import 'package:ecobasket/services/install_service.dart';
import 'package:ecobasket/services/open_food_facts_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
// ignore: implementation_imports
import 'package:mobile_scanner/src/mobile_scanner_view_attributes.dart';
// ignore: implementation_imports
import 'package:mobile_scanner/src/objects/start_options.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A camera for tests: records whether it is running.
class FakeCamera extends MobileScannerPlatform {
  bool running = false;
  int starts = 0;

  @override
  Stream<BarcodeCapture?> get barcodesStream => const Stream.empty();

  @override
  Stream<TorchState> get torchStateStream => const Stream.empty();

  @override
  Stream<double> get zoomScaleStateStream => const Stream.empty();

  @override
  Widget buildCameraView() => const SizedBox.expand();

  @override
  Future<MobileScannerViewAttributes> start(StartOptions startOptions) async {
    running = true;
    starts++;
    return const MobileScannerViewAttributes(
        currentTorchMode: TorchState.unavailable, size: Size(1920, 1080));
  }

  @override
  Future<void> stop() async => running = false;

  @override
  Future<void> updateScanWindow(Rect? window) async {}

  @override
  Future<void> dispose() async => running = false;
}

http.Response json(String name, int status) => http.Response(
    File('test/fixtures/off_$name.json').readAsStringSync(), status,
    headers: {'content-type': 'application/json; charset=utf-8'});

/// The camera and its barcode reader use the most power in the app, so they
/// run only while the scanner is what the person sees.
void main() {
  late FakeCamera camera;
  late BasketStore store;

  setUp(() async {
    camera = FakeCamera();
    MobileScannerPlatform.instance = camera;
    SharedPreferences.setMockInitialValues({});
    SharedPreferences.resetStatic();
    store = await BasketStore.load();
    await store.setCountry(Country.austria);
  });

  Future<void> openScanner(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final service = OpenFoodFactsService(
        client: MockClient((_) async => json('4099200020136', 200)));
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: store),
        ChangeNotifierProvider.value(value: AccountService(store, null)),
        ChangeNotifierProvider<InstallService?>.value(value: null),
      ],
      child: MaterialApp(home: ScannerScreen(service: service)),
    ));
    await tester.pump();
    await tester.pump();
  }

  Future<void> lookUpByTyping(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Type barcode'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '4099200020136');
    await tester.tap(find.text('Look up'));
    await tester.pump();
    await tester.pump();
    await tester.pumpAndSettle();
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  }

  testWidgets('the camera runs while the scanner is open', (tester) async {
    await openScanner(tester);
    expect(camera.running, isTrue);
    await finish(tester);
  });

  testWidgets('the camera stops under the product page and runs again after',
      (tester) async {
    await openScanner(tester);
    await lookUpByTyping(tester);
    expect(find.byType(ProductDetailScreen), findsOneWidget);
    expect(camera.running, isFalse);

    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(ProductDetailScreen), findsNothing);
    expect(camera.running, isTrue);
    await finish(tester);
  });

  testWidgets('the camera stops while the app is hidden', (tester) async {
    await openScanner(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await tester.pump();
    expect(camera.running, isFalse);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(camera.running, isTrue);
    await finish(tester);
  });

  testWidgets('coming back to the app under the product page leaves it off',
      (tester) async {
    await openScanner(tester);
    await lookUpByTyping(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(camera.running, isFalse);
    await finish(tester);
  });

  test('the barcode reader pauses between tries', () {
    // The web reader, ZXing, tries again at once after every frame without a
    // barcode, which keeps the phone's processor fully busy. It runs only in
    // a browser, so this checks the patch itself.
    final reader = File('third_party/mobile_scanner/lib/src/web/zxing/'
            'zxing_barcode_reader.dart')
        .readAsStringSync();
    final pause = RegExp(r'timeBetweenDecodingAttempts = (\d+)')
        .firstMatch(reader)
        ?.group(1);
    expect(pause, isNotNull);
    expect(int.parse(pause!), inInclusiveRange(150, 400));
  });
}
