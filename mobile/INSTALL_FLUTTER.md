# Installing Flutter on macOS

Flutter is not currently installed on your system. Follow these steps to install it:

## Option 1: Install Flutter using Homebrew (Recommended)

1. **Install Homebrew** (if not already installed):
   ```bash
   /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
   ```

2. **Install Flutter**:
   ```bash
   brew install --cask flutter
   ```

3. **Verify Installation**:
   ```bash
   flutter --version
   flutter doctor
   ```

## Option 2: Manual Installation

1. **Download Flutter SDK**:
   - Visit: https://docs.flutter.dev/get-started/install/macos
   - Download the latest stable Flutter SDK for macOS
   - Extract the zip file to a location like `~/development/flutter`

2. **Add Flutter to PATH**:
   Add Flutter to your PATH by editing your `~/.zshrc` file:
   ```bash
   nano ~/.zshrc
   ```
   
   Add this line (adjust path if you installed elsewhere):
   ```bash
   export PATH="$PATH:$HOME/development/flutter/bin"
   ```
   
   Or if you installed via Homebrew, it should already be in PATH.

3. **Reload your shell**:
   ```bash
   source ~/.zshrc
   ```

4. **Verify Installation**:
   ```bash
   flutter --version
   flutter doctor
   ```

## After Installation

1. **Run Flutter Doctor** to check for any missing dependencies:
   ```bash
   flutter doctor
   ```

2. **Install Missing Dependencies**:
   Flutter doctor will tell you what's missing. Common items:
   - Xcode (for iOS development): Install from App Store
   - Android Studio (for Android development): Download from https://developer.android.com/studio
   - CocoaPods (for iOS): `sudo gem install cocoapods`

3. **Accept Android Licenses** (if developing for Android):
   ```bash
   flutter doctor --android-licenses
   ```

## Once Flutter is Installed

Return to the mobile directory and continue setup:

```bash
cd mobile
flutter create .
flutter pub get
```

Then configure the API URL in `lib/config/api_config.dart` and run the app!

## Troubleshooting

- **Command not found after installation**: Make sure you've restarted your terminal or run `source ~/.zshrc`
- **Xcode issues**: Make sure Xcode Command Line Tools are installed: `xcode-select --install`
- **Android issues**: Make sure Android Studio is installed and Android SDK is configured



