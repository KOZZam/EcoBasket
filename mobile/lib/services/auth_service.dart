import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user.dart';
import 'api_service.dart';

class AuthService extends ChangeNotifier {
  User? _currentUser;
  bool _isLoading = false;

  User? get currentUser => _currentUser;
  bool get isLoading => _isLoading;
  bool get isAuthenticated => _currentUser != null;

  Future<bool> login(String email) async {
  _isLoading = true;
  notifyListeners();

  try {
    final apiService = ApiService();
    
    // Search for user by email
    final user = await apiService.getUserByEmail(email);
    
    if (user != null) {
      // User found - store their ID and load user data
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('user_id', user.id);
      _currentUser = user;
      _isLoading = false;
      notifyListeners();
      return true;
    }

    // User not found
    _isLoading = false;
    notifyListeners();
    return false;
  } catch (e) {
    debugPrint('Login error: $e');
    _isLoading = false;
    notifyListeners();
    return false;
  }
}

  Future<bool> register(Map<String, dynamic> userData) async {
    _isLoading = true;
    notifyListeners();

    try {
      final apiService = ApiService();
      _currentUser = await apiService.createUser(userData);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('user_id', _currentUser!.id);

      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> loadUser(int userId) async {
    try {
      final apiService = ApiService();
      _currentUser = await apiService.getUser(userId);
      notifyListeners();
    } catch (e) {
      debugPrint('Failed to load user: $e');
    }
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('user_id');
    _currentUser = null;
    notifyListeners();
  }

  Future<void> updateUser(Map<String, dynamic> userData) async {
    if (_currentUser == null) return;

    try {
      final apiService = ApiService();
      _currentUser = await apiService.updateUser(_currentUser!.id, userData);
      notifyListeners();
    } catch (e) {
      debugPrint('Failed to update user: $e');
      rethrow;
    }
  }
}



