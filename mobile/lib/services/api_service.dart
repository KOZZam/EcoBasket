import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import '../config/api_config.dart';
import '../models/user.dart';
import '../models/product.dart';
import '../models/cart.dart';

class ApiService extends ChangeNotifier {
  static const String baseUrl = ApiConfig.baseUrl;
  
  // Helper method to get full URL
  String _url(String endpoint) => '$baseUrl$endpoint'; //взывает к ендпоинту на сервере, например, /users или /products 

  // Health Check
  Future<bool> checkHealth() async {
    try {
      final response = await http.get(Uri.parse(_url('/health')));
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('Health check failed: $e');
      return false;
    }
  }

  // User endpoints
  Future<User> createUser(Map<String, dynamic> userData) async {
    final response = await http.post(
      Uri.parse(_url('/users')),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(userData),
    );

    if (response.statusCode == 201) {
      return User.fromJson(jsonDecode(response.body));
    } else {
      throw Exception('Failed to create user: ${response.body}');
    }
  }

  Future<User> getUser(int userId) async {
    final response = await http.get(Uri.parse(_url('/users/$userId')));

    if (response.statusCode == 200) {
      return User.fromJson(jsonDecode(response.body));
    } else {
      throw Exception('Failed to get user: ${response.body}');
    }
  }

Future<User?> getUserByEmail(String email) async {
  try {
    final response = await http.get(
  Uri.parse(_url('/users/email/${Uri.encodeComponent(email)}'))
);
    if (response.statusCode == 200) {
      return User.fromJson(jsonDecode(response.body));
    } else if (response.statusCode == 404) {
      return null; // User not found
    } else {
      throw Exception('Failed to get user: ${response.body}');
    }
  } catch (e) {
    debugPrint('Error getting user by email: $e');
    return null;
  }
}

  Future<User> updateUser(int userId, Map<String, dynamic> userData) async {
    final response = await http.put(
      Uri.parse(_url('/users/$userId')),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(userData),
    );

    if (response.statusCode == 200) {
      return User.fromJson(jsonDecode(response.body));
    } else {
      throw Exception('Failed to update user: ${response.body}');
    }
  }

  Future<double> getUserImpact(int userId) async {
    final response = await http.get(Uri.parse(_url('/users/$userId/impact')));

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return (data['total_impact'] ?? 0).toDouble();
    } else {
      throw Exception('Failed to get user impact: ${response.body}');
    }
  }

  // Product endpoints
  Future<Product> getProductByBarcode(String barcode) async {
    final response = await http.get(Uri.parse(_url('/products/barcode/$barcode')));

    if (response.statusCode == 200) {
      return Product.fromJson(jsonDecode(response.body));
    } else {
      throw Exception('Product not found');
    }
  }

  Future<Product> getProduct(int productId) async {
    final response = await http.get(Uri.parse(_url('/products/$productId')));

    if (response.statusCode == 200) {
      return Product.fromJson(jsonDecode(response.body));
    } else {
      throw Exception('Product not found');
    }
  }

  Future<List<SustainableAlternative>> getAlternatives(int productId) async {
    final response = await http.get(
      Uri.parse(_url('/products/$productId/alternatives')),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return (data['alternatives'] as List)
          .map((alt) => SustainableAlternative.fromJson(alt))
          .toList();
    } else {
      return [];
    }
  }

  Future<List<Product>> searchProducts(String query, {int limit = 20}) async {
    final response = await http.get(
      Uri.parse(_url('/products/search?q=$query&limit=$limit')),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return (data['products'] as List)
          .map((p) => Product.fromJson(p))
          .toList();
    } else {
      return [];
    }
  }

  // Scan endpoints
  Future<Map<String, dynamic>> scanProduct(String barcode, int? userId) async {
    final response = await http.post(
      Uri.parse(_url('/scan')),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'barcode': barcode,
        if (userId != null) 'user_id': userId,
      }),
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Failed to scan product: ${response.body}');
    }
  }

  // Cart endpoints
  Future<Cart> getOrCreateActiveCart(int userId) async {
    final response = await http.get(
      Uri.parse(_url('/users/$userId/carts/active')),
    );

    if (response.statusCode == 200) {
      return Cart.fromJson(jsonDecode(response.body));
    } else {
      throw Exception('Failed to get cart: ${response.body}');
    }
  }

  Future<Cart> createCart(int userId, {String? shopName}) async {
    final response = await http.post(
      Uri.parse(_url('/users/$userId/carts')),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        if (shopName != null) 'shop_name': shopName,
      }),
    );

    if (response.statusCode == 201) {
      return Cart.fromJson(jsonDecode(response.body));
    } else {
      throw Exception('Failed to create cart: ${response.body}');
    }
  }

  Future<CartItem> addToCart(int cartId, int productId, int quantity, {int? userId}) async {
    final response = await http.post(
      Uri.parse(_url('/carts/$cartId/items')),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'product_id': productId,
        'quantity': quantity,
        if (userId != null) 'user_id': userId,
      }),
    );

    if (response.statusCode == 201) {
      return CartItem.fromJson(jsonDecode(response.body));
    } else {
      throw Exception('Failed to add to cart: ${response.body}');
    }
  }

  Future<void> removeFromCart(int cartId, int productId) async {
    final response = await http.delete(
      Uri.parse(_url('/carts/$cartId/items/$productId')),
    );

    if (response.statusCode != 200) {
      throw Exception('Failed to remove from cart: ${response.body}');
    }
  }

  Future<CartItem> updateCartItemQuantity(int cartId, int productId, int quantity) async {
    final response = await http.put(
      Uri.parse(_url('/carts/$cartId/items/$productId')),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'quantity': quantity}),
    );

    if (response.statusCode == 200) {
      return CartItem.fromJson(jsonDecode(response.body));
    } else {
      throw Exception('Failed to update cart item: ${response.body}');
    }
  }

  Future<Cart> confirmCart(int cartId) async {
    final response = await http.post(
      Uri.parse(_url('/carts/$cartId/confirm')),
    );

    if (response.statusCode == 200) {
      return Cart.fromJson(jsonDecode(response.body));
    } else {
      throw Exception('Failed to confirm cart: ${response.body}');
    }
  }

  // Scan history
  Future<List<Map<String, dynamic>>> getScanHistory(int userId) async {
    final response = await http.get(
      Uri.parse(_url('/users/$userId/scan-history')),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return List<Map<String, dynamic>>.from(data['scans']);
    } else {
      return [];
    }
  }
}

