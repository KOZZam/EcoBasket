import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'services/api_service.dart';
import 'services/auth_service.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/scanner_screen.dart';
import 'screens/product_detail_screen.dart';
import 'screens/cart_screen.dart';
import 'screens/profile_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const EcoBasketApp()); //Некоторые плагины (например, SharedPreferences) требуют, чтобы движок Flutter уже был инициализирован. Если убрать эту строку, при раннем обращении к SharedPreferences можно получить ошибку.
}

class EcoBasketApp extends StatelessWidget {
  const EcoBasketApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthService()), // AuthService - хранит информацию о пользователе и состояние работы с сервером, Provider - способ управления состоянием вo Flutter, 
        ChangeNotifierProvider(create: (_) => ApiService()),
      ],
      child: MaterialApp( // MaterialApp - основной виджет приложения, который управляет навигацией и темой
        title: 'EcoBasket',
        debugShowCheckedModeBanner: false,
        theme: ThemeData( //цветовая схема приложения, шрифты, стили кнопок и т.д.
          primarySwatch: Colors.green,
          primaryColor: const Color(0xFF4CAF50),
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
        home: const AuthWrapper(), // AuthWrapper - проверяет, авторизован ли пользователь, и перенаправляет его на соответствующий экран (HomeScreen или LoginScreen)
        routes: {
          '/home': (context) => const HomeScreen(),
          '/scanner': (context) => const ScannerScreen(),
          // '/product': (context) => const ProductDetailScreen(), // Removed - navigated directly with data
          '/cart': (context) => const CartScreen(),
          '/profile': (context) => const ProfileScreen(),
        },
      ),
    );
  }
}

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  bool _isLoading = true;
  bool _isLoggedIn = false;

  @override
  void initState() {
    super.initState();
    _checkAuthStatus();
  }

  Future<void> _checkAuthStatus() async {
    final prefs = await SharedPreferences.getInstance();
    final userId = prefs.getInt('user_id');
    setState(() {
      _isLoggedIn = userId != null;
      _isLoading = false;
    });
    
    if (_isLoggedIn && mounted) {
      final authService = Provider.of<AuthService>(context, listen: false);
      await authService.loadUser(userId!); //Прогружает данные пользователя из SharedPreferences при запуске приложения, если пользователь уже авторизован.
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }
    
    return _isLoggedIn ? const HomeScreen() : const LoginScreen();
  }
}



