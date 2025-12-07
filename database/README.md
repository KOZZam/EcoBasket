# EcoBasket Database Setup

This directory contains the database schema and configuration for the EcoBasket mobile scanner application.

## Application Overview

EcoBasket is a mobile app (iOS and Android) that allows users to:
- Scan product barcodes to get product information
- View carbon footprint and emissions data
- See sustainable alternatives
- Add products to a basket
- Get estimates of emissions avoided by making smarter choices

## Database Schema

The database includes the following tables:

- **users** - User profiles with address and impact tracking
- **manufacturers** - Manufacturer information
- **products** - Product catalog with barcodes, emissions, and details
- **sustainable_alternatives** - Links between products and their eco-friendly alternatives
- **carts** - Shopping baskets with emissions tracking
- **cart_items** - Products added to carts
- **scan_history** - History of all scanned products for analytics

## Setup Instructions

### SQLite (Development - Recommended for getting started)

1. **Python Setup:**
   ```bash
   # Install Python dependencies (if using SQLAlchemy)
   pip install sqlalchemy
   
   # Initialize the database
   python database/init_db.py
   ```

2. **Node.js Setup:**
   ```bash
   # Install dependencies
   npm install sqlite3 sequelize  # or your preferred ORM
   
   # Run schema.sql using your database client
   sqlite3 data/ecobasket.db < database/schema.sql
   ```

### PostgreSQL (Production)

1. **Install PostgreSQL** (if not already installed)

2. **Create database:**
   ```bash
   createdb ecobasket
   ```

3. **Run schema:**
   ```bash
   psql ecobasket < database/schema.sql
   ```

4. **Set environment variables:**
   ```bash
   export DB_HOST=localhost
   export DB_PORT=5432
   export DB_NAME=ecobasket
   export DB_USER=postgres
   export DB_PASSWORD=your_password
   ```

## Configuration

- **Python:** Use `database/config.py` to get database configuration
- **Node.js:** Use `database/config.js` to get database configuration

## Database Location

- **SQLite:** `data/ecobasket.db` (created automatically)
- **PostgreSQL:** Configured via environment variables

## Notes

- The schema uses SQLite syntax by default. For PostgreSQL, you may need to adjust:
  - `INTEGER PRIMARY KEY AUTOINCREMENT` → `SERIAL PRIMARY KEY`
  - `TIMESTAMP DEFAULT CURRENT_TIMESTAMP` → `TIMESTAMP DEFAULT NOW()`
- The `data/` directory is gitignored and will be created automatically

