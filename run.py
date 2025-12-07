#!/usr/bin/env python3
"""
Run the EcoBasket Flask application
"""
import os
from app import create_app

# Get environment (development, production, test)
env = os.getenv('FLASK_ENV', 'development')

app = create_app(env)

if __name__ == '__main__':
    port = int(os.getenv('PORT', 5001))
    debug = env == 'development'
    app.run(host='0.0.0.0', port=port, debug=debug)




