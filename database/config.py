"""
Database configuration for EcoBasket application
Supports SQLite (development) and PostgreSQL (production)
"""
import os
from pathlib import Path

# Database configuration
DATABASE_CONFIG = {
    'development': {
        'type': 'sqlite',
        'database': str(Path(__file__).parent.parent / 'data' / 'ecobasket.db'),
        'echo': True  # Log SQL queries
    },
    'production': {
        'type': 'postgresql',
        'host': os.getenv('DB_HOST', 'localhost'),
        'port': int(os.getenv('DB_PORT', 5432)),
        'database': os.getenv('DB_NAME', 'ecobasket'),
        'user': os.getenv('DB_USER', 'postgres'),
        'password': os.getenv('DB_PASSWORD', ''),
        'echo': False
    },
    'test': {
        'type': 'sqlite',
        'database': ':memory:',  # In-memory database for testing
        'echo': False
    }
}

def get_database_url(environment='development'):
    """Get database URL for the specified environment"""
    config = DATABASE_CONFIG.get(environment, DATABASE_CONFIG['development'])
    
    if config['type'] == 'sqlite':
        return f"sqlite:///{config['database']}"
    elif config['type'] == 'postgresql':
        return (
            f"postgresql://{config['user']}:{config['password']}"
            f"@{config['host']}:{config['port']}/{config['database']}"
        )
    else:
        raise ValueError(f"Unsupported database type: {config['type']}")

def get_config(environment='development'):
    """Get database configuration for the specified environment"""
    return DATABASE_CONFIG.get(environment, DATABASE_CONFIG['development'])




