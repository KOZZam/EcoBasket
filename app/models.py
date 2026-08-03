"""
Re-export models from database for convenience - достает модели из database.py и делает их доступными для импорта из app.models
"""
from app.database import (
    User, Product, Cart, CartItem, SustainableAlternative,
    ScanHistory, Manufacturer
)

__all__ = [
    'User', 'Product', 'Cart', 'CartItem', 
    'SustainableAlternative', 'ScanHistory', 'Manufacturer'
]




