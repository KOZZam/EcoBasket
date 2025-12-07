"""
Re-export models from database for convenience
"""
from app.database import (
    User, Product, Cart, CartItem, SustainableAlternative,
    ScanHistory, Manufacturer
)

__all__ = [
    'User', 'Product', 'Cart', 'CartItem', 
    'SustainableAlternative', 'ScanHistory', 'Manufacturer'
]




