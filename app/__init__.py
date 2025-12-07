"""
EcoBasket Flask Application
"""
from flask import Flask
from flask_cors import CORS
from app.database import db, init_db
from app.routes import register_routes

def create_app(config_name='development'):
    """Create and configure the Flask application"""
    app = Flask(__name__)
    
    # Enable CORS for mobile app
    CORS(app, resources={r"/api/*": {"origins": "*"}})
    
    # Load configuration
    from database.config import get_config
    config = get_config(config_name)
    
    # Database configuration
    from database.config import get_database_url
    app.config['SQLALCHEMY_DATABASE_URI'] = get_database_url(config_name)
    app.config['SQLALCHEMY_TRACK_MODIFICATIONS'] = False
    app.config['SECRET_KEY'] = 'your-secret-key-change-in-production'
    
    # Initialize database
    db.init_app(app)
    
    # Register routes
    register_routes(app)
    
    # Create tables on first run (only if using SQLite or first time)
    with app.app_context():
        try:
            init_db()
        except Exception as e:
            # Tables might already exist, that's okay
            pass
    
    return app

