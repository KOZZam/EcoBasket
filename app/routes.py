"""
API Routes for EcoBasket - достает информацию из базы данных и предоставляет ее через REST API. Найти клиента по ID, его корзину, историю и т,д
Принимает запросы и возвращает ответы.
"""
from flask import Blueprint, request, jsonify
from app.database import db, User, Product, Cart, CartItem, SustainableAlternative, ScanHistory
from app.services import (
    ProductService, CartService, ScanService, UserService
)

def register_routes(app):
    """Register all API routes"""
    api = Blueprint('api', __name__, url_prefix='/api')
    
    # Health check
    @api.route('/health', methods=['GET'])
    def health():
        return jsonify({'status': 'ok', 'message': 'EcoBasket API is running'}), 200
    
    # User routes
    @api.route('/users', methods=['POST'])
    def create_user():
        """Create a new user"""
        try:
            data = request.get_json()
            required_fields = ['first_name', 'last_name', 'email']
            
            if not all(field in data for field in required_fields):
                return jsonify({'error': 'Missing required fields'}), 400
            
            # Check if user already exists
            if UserService.get_user_by_email(data['email']):
                return jsonify({'error': 'User with this email already exists'}), 409
            
            user = UserService.create_user(data)
            return jsonify(user.to_dict()), 201
        except Exception as e:
            return jsonify({'error': str(e)}), 500
    
    @api.route('/users/<int:user_id>', methods=['GET'])
    def get_user(user_id):
        """Get user by ID"""
        user = UserService.get_user_by_id(user_id)
        if not user:
            return jsonify({'error': 'User not found'}), 404
        return jsonify(user.to_dict()), 200
    
    @api.route('/users/<int:user_id>', methods=['PUT'])
    def update_user(user_id):
        """Update user information"""
        try:
            data = request.get_json()
            user = UserService.update_user(user_id, data)
            if not user:
                return jsonify({'error': 'User not found'}), 404
            return jsonify(user.to_dict()), 200
        except Exception as e:
            return jsonify({'error': str(e)}), 500
    
    @api.route('/users/<int:user_id>/impact', methods=['GET'])
    def get_user_impact(user_id):
        """Get user's total impact"""
        user = UserService.get_user_by_id(user_id)
        if not user:
            return jsonify({'error': 'User not found'}), 404
        return jsonify({
            'user_id': user_id,
            'total_impact': float(user.impact) if user.impact else 0
        }), 200

    @api.route('/users/email/<email>', methods=['GET'])
    def get_user_by_email(email):
        """Get user by email"""
        user = UserService.get_user_by_email(email)
        if not user:
            return jsonify({'error': 'User not found'}), 404
        return jsonify(user.to_dict()), 200

    # Product routes
    @api.route('/products/barcode/<barcode>', methods=['GET'])
    def get_product_by_barcode(barcode):
        """Get product by barcode"""
        product = ProductService.get_product_by_barcode(barcode)
        if not product:
            from app.product_service import import_product_from_off
            product = import_product_from_off(barcode)
        
        if not product:
            return jsonify({'error': 'Product not found'}), 404

        return jsonify(product.to_dict(include_manufacturer=True)), 200
    
    @api.route('/products/<int:product_id>', methods=['GET'])
    def get_product(product_id):
        """Get product by ID"""
        product = Product.query.get(product_id)
        if not product:
            return jsonify({'error': 'Product not found'}), 404
        return jsonify(product.to_dict(include_manufacturer=True)), 200
    
    @api.route('/products/<int:product_id>/alternatives', methods=['GET'])
    def get_alternatives(product_id):
        """Get sustainable alternatives for a product"""
        product = Product.query.get(product_id)
        if not product:
            return jsonify({'error': 'Product not found'}), 404
        
        alternatives = ProductService.get_sustainable_alternatives(product_id)
        return jsonify({
            'product_id': product_id,
            'alternatives': alternatives
        }), 200
    
    @api.route('/products/search', methods=['GET'])
    def search_products():
        """Search products by name"""
        query = request.args.get('q', '')
        limit = int(request.args.get('limit', 20))
        
        if not query:
            return jsonify({'error': 'Query parameter "q" is required'}), 400
        
        products = ProductService.search_products(query, limit)
        return jsonify({
            'products': [p.to_dict() for p in products]
        }), 200
    
    # Cart routes
    @api.route('/users/<int:user_id>/carts', methods=['POST'])
    def create_cart(user_id):
        """Create a new cart for user"""
        user = UserService.get_user_by_id(user_id)
        if not user:
            return jsonify({'error': 'User not found'}), 404
        
        data = request.get_json() or {}
        cart = CartService.get_or_create_active_cart(user_id)
        
        if data.get('shop_name'):
            cart.shop_name = data['shop_name']
            db.session.commit()
        
        return jsonify(cart.to_dict(include_items=True)), 201
    
    @api.route('/users/<int:user_id>/carts/active', methods=['GET'])
    def get_active_cart(user_id):
        """Get active cart for user"""
        user = UserService.get_user_by_id(user_id)
        if not user:
            return jsonify({'error': 'User not found'}), 404
        
        cart = CartService.get_or_create_active_cart(user_id)
        return jsonify(cart.to_dict(include_items=True)), 200
    
    @api.route('/carts/<int:cart_id>', methods=['GET'])
    def get_cart(cart_id):
        """Get cart by ID"""
        cart = Cart.query.get(cart_id)
        if not cart:
            return jsonify({'error': 'Cart not found'}), 404
        return jsonify(cart.to_dict(include_items=True)), 200
    
    @api.route('/carts/<int:cart_id>/items', methods=['POST'])
    def add_to_cart(cart_id):
        """Add product to cart"""
        try:
            data = request.get_json()
            product_id = data.get('product_id')
            quantity = data.get('quantity', 1)
            user_id = data.get('user_id')  # For scan history
            
            if not product_id:
                return jsonify({'error': 'product_id is required'}), 400
            
            product = Product.query.get(product_id)
            if not product:
                return jsonify({'error': 'Product not found'}), 404
            
            cart_item = CartService.add_product_to_cart(cart_id, product_id, quantity)
            
            # Record scan if user_id provided
            if user_id:
                ScanService.record_scan(user_id, product_id, product.bar_code, added_to_cart=True)
            
            return jsonify(cart_item.to_dict(include_product=True)), 201
        except Exception as e:
            return jsonify({'error': str(e)}), 500
    
    @api.route('/carts/<int:cart_id>/items/<int:product_id>', methods=['DELETE'])
    def remove_from_cart(cart_id, product_id):
        """Remove product from cart"""
        success = CartService.remove_product_from_cart(cart_id, product_id)
        if not success:
            return jsonify({'error': 'Item not found in cart'}), 404
        return jsonify({'message': 'Item removed from cart'}), 200
    
    @api.route('/carts/<int:cart_id>/items/<int:product_id>', methods=['PUT'])
    def update_cart_item(cart_id, product_id):
        """Update cart item quantity"""
        data = request.get_json()
        quantity = data.get('quantity')
        
        if quantity is None:
            return jsonify({'error': 'quantity is required'}), 400
        
        cart_item = CartService.update_cart_item_quantity(cart_id, product_id, quantity)
        if not cart_item:
            return jsonify({'error': 'Item not found in cart'}), 404
        
        return jsonify(cart_item.to_dict(include_product=True)), 200
    
    @api.route('/carts/<int:cart_id>/confirm', methods=['POST'])
    def confirm_cart(cart_id):
        """Confirm cart and calculate emissions avoided"""
        cart = CartService.confirm_cart(cart_id)
        if not cart:
            return jsonify({'error': 'Cart not found or already confirmed'}), 404
        
        return jsonify(cart.to_dict(include_items=True)), 200
    
    # Scan routes
    @api.route('/scan', methods=['POST'])
    def scan_product():
        """Scan a product barcode"""
        try:
            data = request.get_json()
            barcode = data.get('barcode')
            user_id = data.get('user_id')

            if not barcode:
                return jsonify({'error': 'barcode is required'}), 400

            # 1. Search local database
            product = ProductService.get_product_by_barcode(barcode)

            # 2. Import from OpenFoodFacts if missing
            if not product:
                from app.product_service import import_product_from_off

                product = import_product_from_off(barcode)

            if not product:
                return jsonify({'error': 'Product not found'}), 404

            # Record scan
            if user_id:
                ScanService.record_scan(
                    user_id,
                    product.id,
                    barcode,
                    added_to_cart=False
                )

            # Get sustainable alternatives
            alternatives = ProductService.get_sustainable_alternatives(product.id)

            return jsonify({
                'product': product.to_dict(include_manufacturer=True),
                'alternatives': alternatives
            }), 200

        except Exception as e:
            return jsonify({'error': str(e)}), 500
    
    @api.route('/users/<int:user_id>/scan-history', methods=['GET'])
    def get_scan_history(user_id):
        """Get user's scan history"""
        user = UserService.get_user_by_id(user_id)
        if not user:
            return jsonify({'error': 'User not found'}), 404
        
        scans = ScanHistory.query.filter_by(user_id=user_id).order_by(
            ScanHistory.scanned_at.desc()
        ).limit(50).all()
        
        return jsonify({
            'scans': [scan.to_dict() for scan in scans]
        }), 200
    
    app.register_blueprint(api)

