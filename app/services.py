"""
Business logic services for EcoBasket
Бизнес-логика для EcoBasket - корзина, пользователь, продукты, история сканирования и т.д.
"""
from app.database import db
from app.models import (
    User, Product, Cart, CartItem, SustainableAlternative, 
    ScanHistory, Manufacturer
)
from sqlalchemy import func
from datetime import datetime

def get_product_name(off_product):
    """
    Get product name from OpenFoodFacts.
    Priority:
    1. English
    2. German
    3. French
    4. Other languages
    5. Generic names
    """

    name_fields = [
        "product_name_en",
        "product_name_de",
        "product_name_fr",
        "product_name_it",
        "product_name_es",
        "product_name_pt",
        "product_name_nl",
        "product_name_pl",
        "product_name_ru",
        "product_name_uk",
        "product_name_cs",
        "product_name_sk",
        "product_name_sv",
        "product_name_da",
        "product_name_fi",
        "product_name_no",
        "product_name_el",
        "product_name_tr",
        "product_name_ar",
        "product_name_he",
        "product_name_ja",
        "product_name_ko",
        "product_name_zh",
        "product_name_hi",

        "product_name",

        "generic_name",
        "generic_name_en",
        "generic_name_de",
        "generic_name_fr",
        "generic_name_it",
        "generic_name_es",
        "generic_name_pt",
        "generic_name_nl",
        "generic_name_pl",
        "generic_name_ru",
        "generic_name_uk",
    ]

    for field in name_fields:
        name = off_product.get(field)

        if isinstance(name, str) and name.strip():
            return name.strip()

    for key, value in off_product.items():
        if key.startswith("product_name_"):
            if isinstance(value, str) and value.strip():
                return value.strip()

    return None

class ProductService:
    @staticmethod
    def get_product_by_barcode(barcode):
        """Get product by barcode"""
        return Product.query.filter_by(bar_code=barcode).first()


    @staticmethod
    def get_sustainable_alternatives(product_id):
        """Get sustainable alternatives for a product"""
        alternatives = SustainableAlternative.query.filter_by(
            original_product_id=product_id
        ).all()

        return [alt.to_dict() for alt in alternatives]


    @staticmethod
    def search_products(query, limit=20):
        """Search products by name"""
        return Product.query.filter(
            Product.product_name.ilike(f'%{query}%')
        ).limit(limit).all()


    @staticmethod
    def import_from_open_food_facts(barcode):

        from app.open_food_facts import get_product_from_off


        existing_product = Product.query.filter_by(
            bar_code=barcode
        ).first()

        if existing_product:
            return existing_product


        off_product = get_product_from_off(barcode)

        if not off_product:
            return None


        print("OFF DATA:")
        print(off_product)


        # Manufacturer

        brand = off_product.get("brands")

        manufacturer = None

        if brand:

            manufacturer = Manufacturer.query.filter_by(
                manufacturer_name=brand
            ).first()

            if not manufacturer:

                manufacturer = Manufacturer(
                    manufacturer_name=brand
                )

                db.session.add(manufacturer)
                db.session.flush()



        # Product name

        product_name = get_product_name(off_product)

        if not product_name:
            return None



        product = Product(

            product_name=product_name,

            bar_code=barcode,

            volume=off_product.get(
                "quantity"
            ),

            prod_made_of=off_product.get(
                "ingredients_text"
            ),

            cat_name=",".join(
                off_product.get("categories_tags") or []
            ),

            product_label=",".join(
                off_product.get("labels_tags") or []
            ),

            packaging_material=",".join(
                off_product.get("packaging_tags") or []
            ),

            image_url=off_product.get(
                "image_url"
            ),

            nutriscore=off_product.get(
                "nutriscore_grade"
            ),

            ecoscore=off_product.get(
                "ecoscore_grade"
            ),

            ecoscore_score=off_product.get(
                "ecoscore_score"
            ),

            manufacturer_id=manufacturer.id 
                if manufacturer else None,

            product_emissions=0
        )


        try:

            db.session.add(product)
            db.session.commit()

        except Exception:

            db.session.rollback()
            raise


        return product

class CartService:
    @staticmethod
    def get_or_create_active_cart(user_id):
        """Get active cart or create a new one"""
        cart = Cart.query.filter_by(
            user_id=user_id,
            status='active'
        ).first()
        
        if not cart:
            cart = Cart(user_id=user_id, status='active')
            db.session.add(cart)
            db.session.commit()
        
        return cart
    
    @staticmethod
    def add_product_to_cart(cart_id, product_id, quantity=1):
        """Add product to cart"""
        # Check if product already in cart
        cart_item = CartItem.query.filter_by(
            cart_id=cart_id,
            product_id=product_id
        ).first()
        
        if cart_item:
            cart_item.quantity += quantity
        else:
            cart_item = CartItem(
                cart_id=cart_id,
                product_id=product_id,
                quantity=quantity
            )
            db.session.add(cart_item)
        
        # Update cart emissions
        CartService._update_cart_emissions(cart_id)
        
        db.session.commit()
        return cart_item
    
    @staticmethod
    def remove_product_from_cart(cart_id, product_id):
        """Remove product from cart"""
        cart_item = CartItem.query.filter_by(
            cart_id=cart_id,
            product_id=product_id
        ).first()
        
        if cart_item:
            db.session.delete(cart_item)
            CartService._update_cart_emissions(cart_id)
            db.session.commit()
            return True
        return False
    
    @staticmethod
    def update_cart_item_quantity(cart_id, product_id, quantity):
        """Update quantity of a cart item"""
        cart_item = CartItem.query.filter_by(
            cart_id=cart_id,
            product_id=product_id
        ).first()
        
        if cart_item:
            if quantity <= 0:
                db.session.delete(cart_item)
            else:
                cart_item.quantity = quantity
            CartService._update_cart_emissions(cart_id)
            db.session.commit()
            return cart_item
        return None
    
    @staticmethod
    def _update_cart_emissions(cart_id):
        """Calculate and update total emissions for a cart"""
        cart = Cart.query.get(cart_id)
        if not cart:
            return
        
        # Calculate total emissions
        total = db.session.query(
            func.sum(Product.product_emissions * CartItem.quantity)
        ).join(
            CartItem, Product.id == CartItem.product_id
        ).filter(
            CartItem.cart_id == cart_id
        ).scalar()
        
        cart.total_emissions = total or 0
        db.session.commit()
    
    @staticmethod
    def confirm_cart(cart_id):
        """Confirm cart and calculate emissions avoided"""
        cart = Cart.query.get(cart_id)
        if not cart or cart.status != 'active':
            return None
        
        # Calculate emissions avoided by checking alternatives
        emissions_avoided = 0
        for item in cart.items:
            alternatives = SustainableAlternative.query.filter_by(
                original_product_id=item.product_id
            ).all()
            
            if alternatives:
                # Get the best alternative (highest reduction)
                best_alt = max(alternatives, key=lambda x: x.emissions_reduction)
                emissions_avoided += float(best_alt.emissions_reduction) * item.quantity
        
        cart.emissions_avoided = emissions_avoided
        cart.status = 'confirmed'
        cart.confirmed_at = datetime.utcnow()
        
        # Update user impact
        user = cart.user
        user.impact = (user.impact or 0) + emissions_avoided
        
        db.session.commit()
        return cart

class ScanService:
    @staticmethod
    def record_scan(user_id, product_id, barcode, added_to_cart=False):
        """Record a product scan"""
        scan = ScanHistory(
            user_id=user_id,
            product_id=product_id,
            bar_code=barcode,
            added_to_cart=added_to_cart
        )
        db.session.add(scan)
        db.session.commit()
        return scan

class UserService:
    @staticmethod
    def create_user(data):
        """Create a new user"""
        user = User(
            first_name=data.get('first_name'),
            last_name=data.get('last_name'),
            email=data.get('email'),
            street=data.get('street'),
            city=data.get('city'),
            region=data.get('region'),
            country=data.get('country'),
            birth_date=datetime.strptime(data['birth_date'], '%Y-%m-%d').date() if data.get('birth_date') else None
        )
        db.session.add(user)
        db.session.commit()
        return user
    
    @staticmethod
    def get_user_by_id(user_id):
        """Get user by ID"""
        return User.query.get(user_id)
    
    @staticmethod
    def get_user_by_email(email):
        """Get user by email"""
        return User.query.filter_by(email=email).first()
    
    @staticmethod
    def update_user(user_id, data):
        """Update user information"""
        user = User.query.get(user_id)
        if not user:
            return None
        
        for key, value in data.items():
            if hasattr(user, key) and value is not None:
                if key == 'birth_date':
                    setattr(user, key, datetime.strptime(value, '%Y-%m-%d').date())
                else:
                    setattr(user, key, value)
        
        db.session.commit()
        return user




