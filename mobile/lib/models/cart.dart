import 'product.dart';

class CartItem {
  final int id;
  final int cartId;
  final int productId;
  final int quantity;
  final String? scannedAt;
  final Product? product;

  CartItem({
    required this.id,
    required this.cartId,
    required this.productId,
    required this.quantity,
    this.scannedAt,
    this.product,
  });

  factory CartItem.fromJson(Map<String, dynamic> json) {
    return CartItem(
      id: json['id'],
      cartId: json['cart_id'],
      productId: json['product_id'],
      quantity: json['quantity'],
      scannedAt: json['scanned_at'],
      product: json['product'] != null
          ? Product.fromJson(json['product'])
          : null,
    );
  }
}

class Cart {
  final int id;
  final int userId;
  final String? cartDate;
  final String? shopName;
  final String status;
  final double totalEmissions;
  final double emissionsAvoided;
  final String? confirmedAt;
  final String? createdAt;
  final List<CartItem> items;

  Cart({
    required this.id,
    required this.userId,
    this.cartDate,
    this.shopName,
    required this.status,
    this.totalEmissions = 0,
    this.emissionsAvoided = 0,
    this.confirmedAt,
    this.createdAt,
    this.items = const [],
  });

  factory Cart.fromJson(Map<String, dynamic> json) {
    return Cart(
      id: json['id'],
      userId: json['user_id'],
      cartDate: json['cart_date'],
      shopName: json['shop_name'],
      status: json['status'],
      totalEmissions: (json['total_emissions'] ?? 0).toDouble(),
      emissionsAvoided: (json['emissions_avoided'] ?? 0).toDouble(),
      confirmedAt: json['confirmed_at'],
      createdAt: json['created_at'],
      items: json['items'] != null
          ? (json['items'] as List)
              .map((item) => CartItem.fromJson(item))
              .toList()
          : [],
    );
  }

  bool get isActive => status == 'active';
  int get itemCount => items.fold(0, (sum, item) => sum + item.quantity);
}



