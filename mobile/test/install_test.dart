import 'package:ecobasket/main.dart';
import 'package:ecobasket/services/basket_store.dart';
import 'package:ecobasket/services/install_device.dart';
import 'package:ecobasket/services/install_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A browser in memory.
class FakeDevice implements InstallDevice {
  FakeDevice(this.way, {this.installed = false, this.canPrompt = false});

  @override
  final InstallWay way;
  @override
  bool installed;
  @override
  bool canPrompt;
  int prompts = 0;
  void Function()? _listener;

  @override
  Future<bool> prompt() async {
    prompts++;
    canPrompt = false;
    return true;
  }

  @override
  void listen(void Function() listener) => _listener = listener;

  void change() => _listener?.call();
}

Future<(BasketStore, SharedPreferences)> fresh() async {
  SharedPreferences.setMockInitialValues({});
  SharedPreferences.resetStatic();
  final store = await BasketStore.load();
  return (store, await SharedPreferences.getInstance());
}

const iPhoneSafari = 'Mozilla/5.0 (iPhone; CPU iPhone OS 18_5 like Mac OS X) '
    'AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.5 Mobile/15E148 '
    'Safari/604.1';
const iPhoneChrome = 'Mozilla/5.0 (iPhone; CPU iPhone OS 18_5 like Mac OS X) '
    'AppleWebKit/605.1.15 (KHTML, like Gecko) CriOS/138.0 Mobile/15E148 '
    'Safari/604.1';
const iPad = 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) '
    'AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.5 Safari/605.1.15';
const androidChrome = 'Mozilla/5.0 (Linux; Android 15; Pixel 8) '
    'AppleWebKit/537.36 (KHTML, like Gecko) Chrome/138.0 Mobile Safari/537.36';
const androidFirefox =
    'Mozilla/5.0 (Android 15; Mobile; rv:140.0) Gecko/140.0 Firefox/140.0';
const macChrome = 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) '
    'AppleWebKit/537.36 (KHTML, like Gecko) Chrome/138.0 Safari/537.36';
const windowsEdge = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) '
    'AppleWebKit/537.36 (KHTML, like Gecko) Chrome/138.0 Safari/537.36 '
    'Edg/138.0';
const macFirefox =
    'Mozilla/5.0 (Macintosh; Intel Mac OS X 15.5; rv:140.0) Gecko/20100101 '
    'Firefox/140.0';

void main() {
  test('works out the install way from the browser', () {
    expect(installWayFor(iPhoneSafari), InstallWay.iosSafari);
    expect(installWayFor(iPhoneChrome), InstallWay.iosOtherBrowser);
    // An iPad says "Macintosh" but has touch.
    expect(installWayFor(iPad, maxTouchPoints: 5), InstallWay.iosSafari);
    expect(installWayFor(iPad), InstallWay.macSafari);
    expect(installWayFor(androidChrome), InstallWay.android);
    expect(installWayFor(androidFirefox), InstallWay.android);
    expect(installWayFor(macChrome), InstallWay.desktopChromium);
    expect(installWayFor(windowsEdge), InstallWay.desktopChromium);
    expect(installWayFor(macFirefox), InstallWay.none);
  });

  test('suggests installing only where it can, and until dismissed',
      () async {
    final (_, prefs) = await fresh();
    final phone = InstallService(FakeDevice(InstallWay.iosSafari), prefs);
    expect(phone.available, isTrue);
    expect(phone.showHomeHint, isTrue);
    await phone.dismissHint();
    expect(phone.showHomeHint, isFalse);
    expect(phone.available, isTrue, reason: 'still in Settings');

    final installed = InstallService(
        FakeDevice(InstallWay.android, installed: true), prefs);
    expect(installed.available, isFalse);

    final (_, prefs2) = await fresh();
    final computer =
        InstallService(FakeDevice(InstallWay.desktopChromium), prefs2);
    expect(computer.available, isTrue);
    expect(computer.showHomeHint, isFalse, reason: 'Home hint on phones only');
    expect(InstallService(FakeDevice(InstallWay.none), prefs2).available,
        isFalse);
  });

  testWidgets('Home: show the steps for an iPhone, then Not now',
      (tester) async {
    tester.view.physicalSize = const Size(393, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final (store, prefs) = await fresh();
    final install = InstallService(FakeDevice(InstallWay.iosSafari), prefs);
    await tester.pumpWidget(EcoBasketApp(store: store, install: install));

    expect(find.text('Add EcoBasket to your Home Screen'), findsOneWidget);
    await tester.tap(find.text('Show me how'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Add to Home Screen"'), findsOneWidget);
    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Not now'));
    await tester.pump();
    expect(find.text('Show me how'), findsNothing);
  });

  testWidgets('Home: one-tap install where the browser offers it',
      (tester) async {
    tester.view.physicalSize = const Size(393, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final (store, prefs) = await fresh();
    final device = FakeDevice(InstallWay.android);
    final install = InstallService(device, prefs);
    await tester.pumpWidget(EcoBasketApp(store: store, install: install));
    expect(find.text('Show me how'), findsOneWidget);

    // Chrome makes its offer a moment after the page opens.
    device.canPrompt = true;
    device.change();
    await tester.pump();
    await tester.tap(find.text('Install'));
    await tester.pumpAndSettle();
    expect(device.prompts, 1);
    expect(find.textContaining('EcoBasket is being installed'), findsOneWidget);

    device.installed = true;
    device.change();
    await tester.pump();
    expect(find.text('Add EcoBasket to your Home Screen'), findsNothing);
  });

  testWidgets('Settings: how to install, gone once installed', (tester) async {
    tester.view.physicalSize = const Size(393, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final (store, prefs) = await fresh();
    final device = FakeDevice(InstallWay.macSafari);
    final install = InstallService(device, prefs);
    await tester.pumpWidget(EcoBasketApp(store: store, install: install));
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Use it like an app'), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Add EcoBasket to your Dock'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Add to Dock'), findsOneWidget);
    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();

    device.installed = true;
    device.change();
    await tester.pump();
    expect(find.text('Use it like an app'), findsNothing);
  });

  testWidgets('no install suggestions without the browser', (tester) async {
    final (store, _) = await fresh();
    await tester.pumpWidget(EcoBasketApp(store: store));
    expect(find.text('Show me how'), findsNothing);
  });

  for (final (name, size, scale) in [
    ('smallest iPhone', const Size(320, 4000), 1.0),
    ('large text', const Size(393, 4000), 2.0),
  ]) {
    testWidgets('install hint and steps fit and are accessible: $name',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final handle = tester.ensureSemantics();
      Future<void> check() async {
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
      }

      final (store, prefs) = await fresh();
      final install =
          InstallService(FakeDevice(InstallWay.iosOtherBrowser), prefs);
      await tester.pumpWidget(EcoBasketApp(store: store, install: install));
      await tester.pumpAndSettle();
      await check();
      await tester.ensureVisible(find.text('Show me how'));
      await tester.tap(find.text('Show me how'));
      await tester.pumpAndSettle();
      await check();
      handle.dispose();
    });
  }
}
