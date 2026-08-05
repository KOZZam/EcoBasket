-- EcoBasket Database Schema
-- Mobile scanner app for tracking product carbon footprint and sustainable alternatives

-- Users table
CREATE TABLE IF NOT EXISTS users (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    email VARCHAR(255) UNIQUE NOT NULL,
    street VARCHAR(255),
    city VARCHAR(100),
    region VARCHAR(100),
    country VARCHAR(100),
    birth_date DATE,
    impact DECIMAL(10, 2) DEFAULT 0,  -- Total emissions avoided by user
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Manufacturers table
CREATE TABLE IF NOT EXISTS manufacturers (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    manufacturer_name VARCHAR(255) UNIQUE NOT NULL,
    manufacturer_country VARCHAR(100),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Products table (main catalog)
CREATE TABLE IF NOT EXISTS products (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    product_name VARCHAR(255) NOT NULL,
    bar_code VARCHAR(50) UNIQUE NOT NULL,  -- Barcode for scanning
    volume VARCHAR(50),  -- Product volume/size
    prod_made_of TEXT,  -- What the product is made of
    product_label VARCHAR(100),  -- Labels like organic, fair trade, etc.
    packaging_material VARCHAR(100),  -- Packaging material type
    image_url VARCHAR(500),
    nutriscore VARCHAR(10),
    ecoscore VARCHAR(10),
    ecoscore_score DECIMAL(10,2),
    product_emissions DECIMAL(10, 2) NOT NULL,  -- Carbon footprint in CO2 equivalent
    cat_name VARCHAR(100),  -- Category name
    manufacturer_id INTEGER,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (manufacturer_id) REFERENCES manufacturers(id) ON DELETE SET NULL
);

-- Sustainable alternatives table (products that are more eco-friendly alternatives)
CREATE TABLE IF NOT EXISTS sustainable_alternatives (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    original_product_id INTEGER NOT NULL,
    alternative_product_id INTEGER NOT NULL,
    emissions_reduction DECIMAL(10, 2) NOT NULL,  -- How much emissions are reduced
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (original_product_id) REFERENCES products(id) ON DELETE CASCADE,
    FOREIGN KEY (alternative_product_id) REFERENCES products(id) ON DELETE CASCADE,
    UNIQUE(original_product_id, alternative_product_id)
);

-- Carts table
CREATE TABLE IF NOT EXISTS carts (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id INTEGER NOT NULL,
    cart_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    shop_name VARCHAR(255),  -- Name of the shop/store
    status VARCHAR(20) DEFAULT 'active',  -- active, confirmed, completed
    total_emissions DECIMAL(10, 2) DEFAULT 0,  -- Total emissions of products in cart
    emissions_avoided DECIMAL(10, 2) DEFAULT 0,  -- Emissions avoided by choosing alternatives
    confirmed_at TIMESTAMP,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

-- Cart items table (products scanned and added to cart)
CREATE TABLE IF NOT EXISTS cart_items (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    cart_id INTEGER NOT NULL,
    product_id INTEGER NOT NULL,
    quantity INTEGER DEFAULT 1,
    scanned_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (cart_id) REFERENCES carts(id) ON DELETE CASCADE,
    FOREIGN KEY (product_id) REFERENCES products(id) ON DELETE CASCADE
);

-- Scan history table (track all scanned products for analytics)
CREATE TABLE IF NOT EXISTS scan_history (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id INTEGER NOT NULL,
    product_id INTEGER NOT NULL,
    bar_code VARCHAR(50) NOT NULL,
    scanned_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    added_to_cart BOOLEAN DEFAULT FALSE,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
    FOREIGN KEY (product_id) REFERENCES products(id) ON DELETE CASCADE
);

-- Indexes for better query performance
CREATE INDEX IF NOT EXISTS idx_users_email ON users(email);
CREATE INDEX IF NOT EXISTS idx_products_bar_code ON products(bar_code);
CREATE INDEX IF NOT EXISTS idx_products_category ON products(cat_name);
CREATE INDEX IF NOT EXISTS idx_products_manufacturer ON products(manufacturer_id);
CREATE INDEX IF NOT EXISTS idx_carts_user_id ON carts(user_id);
CREATE INDEX IF NOT EXISTS idx_carts_status ON carts(status);
CREATE INDEX IF NOT EXISTS idx_cart_items_cart_id ON cart_items(cart_id);
CREATE INDEX IF NOT EXISTS idx_cart_items_product_id ON cart_items(product_id);
CREATE INDEX IF NOT EXISTS idx_scan_history_user_id ON scan_history(user_id);
CREATE INDEX IF NOT EXISTS idx_scan_history_bar_code ON scan_history(bar_code);
CREATE INDEX IF NOT EXISTS idx_alternatives_original ON sustainable_alternatives(original_product_id);
CREATE INDEX IF NOT EXISTS idx_alternatives_alternative ON sustainable_alternatives(alternative_product_id);

