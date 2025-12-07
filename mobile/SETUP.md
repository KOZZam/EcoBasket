# Flutter Project Setup

This directory contains a Flutter mobile application. To set it up properly, follow these steps:

## Initial Setup

1. **Initialize Flutter Project Structure** (if not already done):
   ```bash
   cd mobile
   flutter create .
   ```
   This will generate the necessary Android and iOS project files.

2. **Install Dependencies**:
   ```bash
   flutter pub get
   ```

3. **Configure API URL**:
   Edit `lib/config/api_config.dart` and set the `baseUrl` based on your environment:
   - iOS Simulator: `http://localhost:5000/api`
   - Android Emulator: `http://10.0.2.2:5000/api`
   - Physical Device: `http://YOUR_COMPUTER_IP:5000/api`

4. **Verify Backend is Running**:
   Make sure your Flask backend is running at the configured URL:
   ```bash
   # From project root
   source venv/bin/activate
   python run.py
   ```

5. **Run the App**:
   ```bash
   # For iOS
   flutter run -d ios
   
   # For Android
   flutter run -d android
   ```

## Troubleshooting

### If `flutter create .` fails:
- Make sure you have Flutter SDK installed: `flutter --version`
- The directory should be empty of Flutter-generated files (lib/ is fine)

### If Android build fails:
- Make sure Android SDK is properly configured
- Run `flutter doctor` to check your setup

### If iOS build fails:
- Make sure Xcode is installed and configured
- Run `flutter doctor` to check your setup
- You may need to run `pod install` in the `ios/` directory

## Next Steps

Once the app is running:
1. Register a new user account
2. Start scanning products!
3. Add products to your cart
4. View your environmental impact



