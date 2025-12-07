# EcoBasket Mobile App

Flutter mobile application for iOS and Android that connects to the EcoBasket Flask backend API.

## Features

- 📱 **Barcode Scanner** - Scan product barcodes using your device camera
- 🌱 **Carbon Footprint** - View product emissions and environmental impact
- 🔄 **Sustainable Alternatives** - Discover eco-friendly alternatives to scanned products
- 🛒 **Smart Basket** - Add products to cart and track emissions
- 📊 **Impact Tracking** - See how much emissions you've avoided by making better choices

## Prerequisites

- Flutter SDK (3.0.0 or higher)
- Dart SDK
- iOS: Xcode (for iOS development)
- Android: Android Studio (for Android development)
- Backend API running (see main README.md)

## Setup

### 1. Install Flutter Dependencies

```bash
cd mobile
flutter pub get
```

### 2. Configure Backend API URL

Edit `lib/services/api_service.dart` and update the `baseUrl` constant:

```dart
// For iOS Simulator
static const String baseUrl = 'http://localhost:5000/api';

// For Android Emulator
static const String baseUrl = 'http://10.0.2.2:5000/api';

// For Physical Device (use your computer's IP address)
static const String baseUrl = 'http://192.168.1.100:5000/api';
```

**Important:** 
- iOS Simulator: Use `localhost` or `127.0.0.1`
- Android Emulator: Use `10.0.2.2` (special alias for host machine)
- Physical Device: Use your computer's local IP address (e.g., `192.168.1.100`)

To find your computer's IP address:
- **macOS/Linux**: Run `ifconfig` or `ip addr`
- **Windows**: Run `ipconfig`

### 3. Start the Backend API

Make sure your Flask backend is running:

```bash
# From the project root
cd ..
source venv/bin/activate
python run.py
```

The API should be running at `http://localhost:5000`

### 4. Run the App

#### iOS

```bash
# Make sure you have an iOS Simulator running or a physical device connected
flutter run -d ios
```

#### Android

```bash
# Make sure you have an Android Emulator running or a physical device connected
flutter run -d android
```

## Project Structure

```
mobile/
├── lib/
│   ├── main.dart                 # App entry point
│   ├── models/                   # Data models
│   │   ├── user.dart
│   │   ├── product.dart
│   │   └── cart.dart
│   ├── services/                 # API and authentication services
│   │   ├── api_service.dart
│   │   └── auth_service.dart
│   └── screens/                  # UI screens
│       ├── home_screen.dart
│       ├── scanner_screen.dart
│       ├── product_detail_screen.dart
│       ├── cart_screen.dart
│       ├── profile_screen.dart
│       └── login_screen.dart
├── android/                      # Android-specific files
├── ios/                          # iOS-specific files
└── pubspec.yaml                  # Flutter dependencies
```

## Permissions

### iOS
Camera permission is configured in `ios/Runner/Info.plist`:
- `NSCameraUsageDescription` - Required for barcode scanning

### Android
Camera permission is configured in `android/app/src/main/AndroidManifest.xml`:
- `CAMERA` - Required for barcode scanning
- `INTERNET` - Required for API calls

## Troubleshooting

### Camera Not Working
- **iOS**: Make sure camera permission is granted in Settings > EcoBasket
- **Android**: Make sure camera permission is granted in app settings
- Check that the device/emulator has a camera available

### API Connection Issues
- Verify the backend is running: `curl http://localhost:5000/api/health`
- Check the `baseUrl` in `api_service.dart` matches your setup
- For physical devices, ensure your phone and computer are on the same network
- Check firewall settings aren't blocking the connection

### Build Errors
- Run `flutter clean` and then `flutter pub get`
- Make sure you have the latest Flutter SDK: `flutter upgrade`
- For iOS: Make sure Xcode is properly configured
- For Android: Make sure Android SDK is properly configured

## Development

### Running in Debug Mode

```bash
flutter run
```

### Building for Release

#### iOS
```bash
flutter build ios
```

#### Android
```bash
flutter build apk
# or for app bundle
flutter build appbundle
```

## Dependencies

- `mobile_scanner` - Barcode scanning functionality
- `http` - HTTP client for API calls
- `provider` - State management
- `shared_preferences` - Local storage for user data
- `intl` - Internationalization and formatting

## License

[Your License Here]



