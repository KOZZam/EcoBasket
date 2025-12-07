# EcoBasket - Mobile Scanner App

A mobile application (iOS and Android) that helps users make more sustainable shopping choices by scanning product barcodes and viewing carbon footprint information.

## Features

- 📱 **Barcode Scanner** - Scan product barcodes to get instant product information
- 🌱 **Carbon Footprint** - View product emissions and environmental impact
- 🔄 **Sustainable Alternatives** - Discover eco-friendly alternatives to scanned products
- 🛒 **Smart Basket** - Add products to basket and track emissions
- 📊 **Impact Tracking** - See how much emissions you've avoided by making better choices

## Tech Stack

- **Mobile**: Flutter (iOS and Android)
- **Backend**: Flask REST API (Python)
- **Database**: SQLite (development) / PostgreSQL (production)

## Setup

### Python Virtual Environment

A Python virtual environment has been created. To set it up:

```bash
# Activate the virtual environment
source venv/bin/activate

# Install dependencies
pip install -r requirements.txt

# Or use the setup script
./setup.sh
```

**On Windows:**
```bash
venv\Scripts\activate
pip install -r requirements.txt
```

### Database Setup

See [database/README.md](database/README.md) for detailed database setup instructions.

**Quick Start:**
```bash
# Make sure virtual environment is activated
source venv/bin/activate

# Initialize database
python database/init_db.py

# Load sample data (optional)
sqlite3 data/ecobasket.db < database/sample_data.sql
```

### Running the Backend API

```bash
# Activate virtual environment
source venv/bin/activate

# Run the Flask application
python run.py
```

The API will be available at `http://localhost:5000`

## Project Structure

```
EcoBasket/
├── app/                  # Flask application
│   ├── __init__.py      # App factory
│   ├── database.py      # Database models and initialization
│   ├── models.py        # Model exports
│   ├── routes.py        # API routes/endpoints
│   └── services.py      # Business logic services
├── database/            # Database schema and configuration
│   ├── schema.sql       # Main database schema
│   ├── sample_data.sql  # Sample data for testing
│   ├── config.py        # Python database configuration
│   ├── config.js        # Node.js database configuration
│   └── init_db.py       # Database initialization script
├── mobile/              # Flutter mobile application
│   ├── lib/             # Dart source code
│   │   ├── models/      # Data models
│   │   ├── services/    # API and auth services
│   │   ├── screens/     # UI screens
│   │   └── config/      # Configuration
│   ├── android/         # Android-specific files
│   ├── ios/             # iOS-specific files
│   └── README.md        # Mobile app setup instructions
├── data/                # Database files (gitignored)
├── run.py               # Application entry point
├── requirements.txt     # Python dependencies
└── README.md            # This file
```

## API Endpoints

### Health Check
- `GET /api/health` - Check API status

### Users
- `POST /api/users` - Create a new user
- `GET /api/users/<user_id>` - Get user by ID
- `PUT /api/users/<user_id>` - Update user information
- `GET /api/users/<user_id>/impact` - Get user's total impact

### Products
- `GET /api/products/barcode/<barcode>` - Get product by barcode
- `GET /api/products/<product_id>` - Get product by ID
- `GET /api/products/<product_id>/alternatives` - Get sustainable alternatives
- `GET /api/products/search?q=<query>` - Search products by name

### Carts
- `POST /api/users/<user_id>/carts` - Create a new cart
- `GET /api/users/<user_id>/carts/active` - Get active cart for user
- `GET /api/carts/<cart_id>` - Get cart by ID
- `POST /api/carts/<cart_id>/items` - Add product to cart
- `PUT /api/carts/<cart_id>/items/<product_id>` - Update cart item quantity
- `DELETE /api/carts/<cart_id>/items/<product_id>` - Remove product from cart
- `POST /api/carts/<cart_id>/confirm` - Confirm cart and calculate emissions avoided

### Scanning
- `POST /api/scan` - Scan a product barcode
- `GET /api/users/<user_id>/scan-history` - Get user's scan history

## API Usage Examples

### Scan a Product
```bash
curl -X POST http://localhost:5000/api/scan \
  -H "Content-Type: application/json" \
  -d '{"barcode": "1234567890123", "user_id": 1}'
```

### Add Product to Cart
```bash
curl -X POST http://localhost:5000/api/carts/1/items \
  -H "Content-Type: application/json" \
  -d '{"product_id": 1, "quantity": 2, "user_id": 1}'
```

### Confirm Cart
```bash
curl -X POST http://localhost:5000/api/carts/1/confirm
```

## Mobile App Setup

The Flutter mobile app is located in the `mobile/` directory. See [mobile/README.md](mobile/README.md) for detailed setup instructions.

**Quick Start:**
```bash
# Navigate to mobile directory
cd mobile

# Install Flutter dependencies
flutter pub get

# Configure API URL in lib/config/api_config.dart
# - iOS Simulator: http://localhost:5000/api
# - Android Emulator: http://10.0.2.2:5000/api
# - Physical Device: http://YOUR_IP_ADDRESS:5000/api

# Run the app
flutter run
```

## Development

1. Set up the database using the instructions in `database/README.md`
2. Install dependencies: `pip install -r requirements.txt`
3. Run the API: `python run.py`
4. Set up and run the mobile app (see [mobile/README.md](mobile/README.md))

## License

[Your License Here]
