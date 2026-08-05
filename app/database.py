"""
Database initialization and models - создает таблицы в базе данных для хранения инфы о пользователях, производителях, продуктах, корзинах и истории сканирования.
"""
import string
from flask_sqlalchemy import SQLAlchemy
from sqlalchemy import event
from datetime import datetime

db = SQLAlchemy()

def init_db():
    """Initialize database tables"""
    db.create_all()

# Models - создает модели с описанием каждого класса данных (пользователь, продукт, производитель, корзина и т.д.) и их полей, а также методов для преобразования в словарь.
class User(db.Model):
    __tablename__ = 'users'
    
    id = db.Column(db.Integer, primary_key=True)
    first_name = db.Column(db.String(100), nullable=False)
    last_name = db.Column(db.String(100), nullable=False)
    email = db.Column(db.String(255), unique=True, nullable=False)
    street = db.Column(db.String(255))
    city = db.Column(db.String(100))
    region = db.Column(db.String(100))
    country = db.Column(db.String(100))
    birth_date = db.Column(db.Date)
    impact = db.Column(db.Numeric(10, 2), default=0) #TO_DO: где это поле обновляется? Оно же должно накапливаться при сканировании  
    created_at = db.Column(db.DateTime, default=datetime.utcnow)
    updated_at = db.Column(db.DateTime, default=datetime.utcnow, onupdate=datetime.utcnow)
    
    # Relationships
    carts = db.relationship('Cart', backref='user', lazy=True, cascade='all, delete-orphan')
    scan_history = db.relationship('ScanHistory', backref='user', lazy=True)
    
    def to_dict(self):
        return {
            'id': self.id,
            'first_name': self.first_name,
            'last_name': self.last_name,
            'email': self.email,
            'street': self.street,
            'city': self.city,
            'region': self.region,
            'country': self.country,
            'birth_date': self.birth_date.isoformat() if self.birth_date else None,
            'impact': float(self.impact) if self.impact else 0,
            'created_at': self.created_at.isoformat() if self.created_at else None
        }

class Manufacturer(db.Model):
    __tablename__ = 'manufacturers'
    
    id = db.Column(db.Integer, primary_key=True)
    manufacturer_name = db.Column(db.String(255), unique=True, nullable=False) #OFF: brands
    manufacturer_country = db.Column(db.String(100)) #OFF: might be from "product - полное описание продукта"
    created_at = db.Column(db.DateTime, default=datetime.utcnow) 
    
    # Relationships
    products = db.relationship('Product', backref='manufacturer', lazy=True)
    
    def to_dict(self):
        return {
            'id': self.id,
            'manufacturer_name': self.manufacturer_name,
            'manufacturer_country': self.manufacturer_country
        }

class Product(db.Model):
    __tablename__ = 'products'
    
    id = db.Column(db.Integer, primary_key=True)
    product_name = db.Column(db.String(255), nullable=False) #OFF: product_name 
    bar_code = db.Column(db.String(50), unique=True, nullable=False)
    volume = db.Column(db.String(50)) #TO-DO: разделить на числовое значение и единицу измерения, чтобы можно было сравнивать продукты по объему OFF: quantity
    prod_made_of = db.Column(db.Text) #OFF: ingredients 
    product_label = db.Column(db.String(100)) #TO-DO: сделать отдельную таблицу с типами этикеток и связать с продуктами, чтобы можно было фильтровать продукты по этикеткам, OFF: labels_tags
    packaging_material = db.Column(db.String(100))
    product_emissions = db.Column(db.Numeric(10, 2), nullable=False)
    cat_name = db.Column(db.String(100)) #OFF: categories_tags
    manufacturer_id = db.Column(db.Integer, db.ForeignKey('manufacturers.id'))
    created_at = db.Column(db.DateTime, default=datetime.utcnow)
    updated_at = db.Column(db.DateTime, default=datetime.utcnow, onupdate=datetime.utcnow)
    image_url = db.Column(db.String(500))
    nutriscore = db.Column(db.String(10))
    ecoscore = db.Column(db.String(10))
    ecoscore_score = db.Column(db.Float)
    
    # To add in our fomatting, from OFF: 
    # nutriscore_grade: string;     // Оценка пищевой ценности от "a" (хорошо) до "e" (плохо)
    # nova_group: number;           // Степень обработки продукта (от 1 до 4, где 4 - ультра-обработанные)
    # ecoscore_grade: string;       // Экологический след (от "a" до "e")
    
    # Relationships
    cart_items = db.relationship('CartItem', backref='product', lazy=True)
    scan_history = db.relationship('ScanHistory', backref='product', lazy=True)
    alternatives_as_original = db.relationship('SustainableAlternative', 
                                               foreign_keys='SustainableAlternative.original_product_id',
                                               backref='original_product', lazy=True)
    alternatives_as_alternative = db.relationship('SustainableAlternative',
                                                  foreign_keys='SustainableAlternative.alternative_product_id',
                                                  backref='alternative_product', lazy=True)
    
    def to_dict(self, include_manufacturer=False):
        data = {
            'id': self.id,
            'product_name': self.product_name,
            'bar_code': self.bar_code,
            'volume': self.volume,
            'prod_made_of': self.prod_made_of,
            'product_label': self.product_label,
            'packaging_material': self.packaging_material,
            'product_emissions': float(self.product_emissions),
            'cat_name': self.cat_name
        }
        if include_manufacturer and self.manufacturer:
            data['manufacturer'] = self.manufacturer.to_dict()
        return data

class SustainableAlternative(db.Model):
    __tablename__ = 'sustainable_alternatives'
    
    id = db.Column(db.Integer, primary_key=True)
    original_product_id = db.Column(db.Integer, db.ForeignKey('products.id'), nullable=False)
    alternative_product_id = db.Column(db.Integer, db.ForeignKey('products.id'), nullable=False)
    emissions_reduction = db.Column(db.Numeric(10, 2), nullable=False)
    created_at = db.Column(db.DateTime, default=datetime.utcnow)
    
    __table_args__ = (db.UniqueConstraint('original_product_id', 'alternative_product_id'),)
    
    def to_dict(self):
        return {
            'id': self.id,
            'original_product_id': self.original_product_id,
            'alternative_product_id': self.alternative_product_id,
            'alternative_product': self.alternative_product.to_dict() if self.alternative_product else None,
            'emissions_reduction': float(self.emissions_reduction)
        }

class Cart(db.Model):
    __tablename__ = 'carts'
    
    id = db.Column(db.Integer, primary_key=True)
    user_id = db.Column(db.Integer, db.ForeignKey('users.id'), nullable=False)
    cart_date = db.Column(db.DateTime, default=datetime.utcnow)
    shop_name = db.Column(db.String(255))
    status = db.Column(db.String(20), default='active')
    total_emissions = db.Column(db.Numeric(10, 2), default=0)
    emissions_avoided = db.Column(db.Numeric(10, 2), default=0)
    confirmed_at = db.Column(db.DateTime)
    created_at = db.Column(db.DateTime, default=datetime.utcnow)
    updated_at = db.Column(db.DateTime, default=datetime.utcnow, onupdate=datetime.utcnow)
    
    # Relationships
    items = db.relationship('CartItem', backref='cart', lazy=True, cascade='all, delete-orphan')
    
    def to_dict(self, include_items=False):
        data = {
            'id': self.id,
            'user_id': self.user_id,
            'cart_date': self.cart_date.isoformat() if self.cart_date else None,
            'shop_name': self.shop_name,
            'status': self.status,
            'total_emissions': float(self.total_emissions) if self.total_emissions else 0,
            'emissions_avoided': float(self.emissions_avoided) if self.emissions_avoided else 0,
            'confirmed_at': self.confirmed_at.isoformat() if self.confirmed_at else None,
            'created_at': self.created_at.isoformat() if self.created_at else None
        }
        if include_items:
            data['items'] = [item.to_dict(include_product=True) for item in self.items]
        return data

class CartItem(db.Model):
    __tablename__ = 'cart_items'
    
    id = db.Column(db.Integer, primary_key=True)
    cart_id = db.Column(db.Integer, db.ForeignKey('carts.id'), nullable=False)
    product_id = db.Column(db.Integer, db.ForeignKey('products.id'), nullable=False)
    quantity = db.Column(db.Integer, default=1)
    scanned_at = db.Column(db.DateTime, default=datetime.utcnow)
    
    def to_dict(self, include_product=False):
        data = {
            'id': self.id,
            'cart_id': self.cart_id,
            'product_id': self.product_id,
            'quantity': self.quantity,
            'scanned_at': self.scanned_at.isoformat() if self.scanned_at else None
        }
        if include_product:
            data['product'] = self.product.to_dict() if self.product else None
        return data

class ScanHistory(db.Model):
    __tablename__ = 'scan_history'
    
    id = db.Column(db.Integer, primary_key=True)
    user_id = db.Column(db.Integer, db.ForeignKey('users.id'), nullable=False)
    product_id = db.Column(db.Integer, db.ForeignKey('products.id'), nullable=False)
    bar_code = db.Column(db.String(50), nullable=False)
    scanned_at = db.Column(db.DateTime, default=datetime.utcnow)
    added_to_cart = db.Column(db.Boolean, default=False)
    
    def to_dict(self):
        return {
            'id': self.id,
            'user_id': self.user_id,
            'product_id': self.product_id,
            'bar_code': self.bar_code,
            'scanned_at': self.scanned_at.isoformat() if self.scanned_at else None,
            'added_to_cart': self.added_to_cart
        }




