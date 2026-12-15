# Setup

See the [main README](../README.md). In short:

```bash
cd mobile
flutter pub get
flutter run
```

No server is needed: the app looks products up in Open Food Facts directly.

For iOS, a full Xcode install is required. After installing it from the App
Store:

```bash
sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer
sudo xcodebuild -runFirstLaunch
```

Then run `flutter doctor` and fix anything it reports for iOS.
