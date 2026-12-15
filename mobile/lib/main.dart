import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'screens/home_screen.dart';
import 'services/basket_store.dart';

Future<void> main() async {
  // Plugins such as SharedPreferences need the Flutter engine started first.
  WidgetsFlutterBinding.ensureInitialized();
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
        // Task 3.1 replaces this with the Figma theme.
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF4CAF50),
            brightness: Brightness.light,
          ),
          useMaterial3: true,
          appBarTheme: const AppBarTheme(
            centerTitle: true,
            elevation: 0,
            backgroundColor: Color(0xFF4CAF50),
            foregroundColor: Colors.white,
          ),
          cardTheme: CardThemeData(
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        home: const HomeScreen(),
      ),
    );
  }
}
