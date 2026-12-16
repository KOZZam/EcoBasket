import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import 'screens/home_screen.dart';
import 'services/basket_store.dart';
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
  runApp(EcoBasketApp(store: store));
}

/// No login (decision D1): the app opens on Home, and everything the person
/// saves stays on the phone in [BasketStore].
class EcoBasketApp extends StatelessWidget {
  const EcoBasketApp({super.key, required this.store});

  final BasketStore store;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: store,
      child: MaterialApp(
        title: 'EcoBasket',
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        builder: (context, child) =>
            ResponsiveFrame(child: child ?? const SizedBox()),
        home: const HomeScreen(),
      ),
    );
  }
}
