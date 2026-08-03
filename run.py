#!/usr/bin/env python3
"""
Run the EcoBasket Flask application
"""
import os
from app import create_app

# Get environment (development, production, test)
env = os.getenv('FLASK_ENV', 'development') #получение переменной окружения FLASK_ENV или установка значения по умолчанию 'development'

app = create_app(env) #создается Flask приложение. 

if __name__ == '__main__': #если этот файл запускается как основной модуль, то выполняется блок кода ниже.
    port = int(os.getenv('PORT', 5001)) #порт, на котором будет запущен сервер. По умолчанию 5001.
    debug = env == 'development' #флаг debug устанавливается в True, если среда разработки - development, иначе False.
    app.run(host='0.0.0.0', port=port, debug=debug) #запускается встроенный Flask-сервер на указанном порту и хосте.



