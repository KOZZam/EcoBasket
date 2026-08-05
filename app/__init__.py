"""
EcoBasket Flask Application
"""
from flask import Flask
from flask_cors import CORS
from flask_migrate import Migrate
from app.database import db, init_db
from app.routes import register_routes

migrate = Migrate()

def create_app(config_name='development'): #создаёт и настраивает приложение Flask
    """Create and configure the Flask application"""
    app = Flask(__name__) #появляется пустое приложение Flask, без API 
    
    # Enable CORS for mobile app
    CORS(app, resources={r"/api/*": {"origins": "*"}}) #позволяет Флаттеру общаться с сервером, Без этого мобильное приложение зачастую не смогло бы отправлять HTTP-запросы.
    
    # Load configuration - development/production/test - режимы конфигурации для разных сред (разработка, продакшн, тестирование)
    from database.config import get_config
    config = get_config(config_name) #TO-DO: это почти неиспользуемая переменная,нужно пересмотреть 
    
    # Database configuration - подключение к базе данных
    from database.config import get_database_url
    app.config['SQLALCHEMY_DATABASE_URI'] = get_database_url(config_name)
    app.config['SQLALCHEMY_TRACK_MODIFICATIONS'] = False
    app.config['SECRET_KEY'] = 'your-secret-key-change-in-production'#TO-DO: поменять это на ссылку на .env  
    
    # Initialize database
    db.init_app(app) #"Работай именно с этим Flask-приложением." 
    migrate.init_app(app, db)
    
    # Register routes
    register_routes(app) #Именно здесь приложение начинает знать, что существует GET /products; POST /scan; GET /basket, или любые другие эндпоинты
    
    # Create tables on first run (only if using SQLite or first time)
    with app.app_context():
        try:
            init_db() #создает DB таблицы 
        except Exception as e: #TO-DO: нужно поменять, чтобы были более конкретные ошибки, а не просто Exception. Например, если таблицы уже существуют, то это не ошибка, а просто нужно пропустить создание таблиц.
            # Tables might already exist, that's okay
            pass
    
    return app

