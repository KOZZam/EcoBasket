import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config/account_config.dart';

import 'screens/home_screen.dart';
import 'services/account_backend.dart';
import 'services/account_service.dart';
import 'services/basket_store.dart';
import 'services/install_device.dart';
import 'services/install_service.dart';
import 'services/supabase_backend.dart';
import 'theme/app_theme.dart';
import 'widgets/responsive_frame.dart';

Future<void> main() async {
  // Plugins such as SharedPreferences need the Flutter engine started first.
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) {
    // The barcode reader comes from our own site (web/vendor), not from
    // unpkg.com, so no third party sees who opens the scanner.
    MobileScannerPlatform.instance
        .setBarcodeLibraryScriptUrl('vendor/zxing/zxing-0.19.1.min.js');
  }
  final store = await BasketStore.load();
  // Early in a new year, the past year's carts become one total.
  await store.archivePastYears();
  final account = AccountService(store, await _accountBackend());
  final install = InstallService(
      browserInstallDevice(), await SharedPreferences.getInstance());
  runApp(EcoBasketApp(store: store, account: account, install: install));
  // After the first frame, so a slow network never delays the app.
  unawaited(account.start());
}

/// The account server, when this build has its settings (see
/// AccountConfig); otherwise none, and the app has no account option.
Future<AccountBackend?> _accountBackend() async {
  if (!AccountConfig.enabled) return null;
  try {
    await Supabase.initialize(
      url: AccountConfig.supabaseUrl,
      publishableKey: AccountConfig.supabaseKey,
      authOptions: SupabaseBackend.authOptions,
    );
    return SupabaseBackend();
  } catch (e) {
    debugPrint('Accounts are off: $e');
    return null;
  }
}

/// The app opens on Home, and everything the person saves stays on the
/// phone in [BasketStore]. Signing in is optional; [AccountService] then
/// keeps a copy in their account.
class EcoBasketApp extends StatelessWidget {
  EcoBasketApp(
      {super.key, required this.store, AccountService? account, this.install})
      : account = account ?? AccountService(store, null);

  final BasketStore store;
  final AccountService account;

  /// Suggests adding EcoBasket to the Home Screen; none in tests.
  final InstallService? install;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: store),
        ChangeNotifierProvider.value(value: account),
        ChangeNotifierProvider<InstallService?>.value(value: install),
      ],
      child: MaterialApp(
        // Replaces the title of web/index.html once the app runs, and search
        // engines read it then, so the two must be the same.
        title: 'EcoBasket: sustainable shopping and food impact scanner',
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        builder: (context, child) =>
            ResponsiveFrame(child: child ?? const SizedBox()),
        home: const HomeScreen(),
      ),
    );
  }
}
