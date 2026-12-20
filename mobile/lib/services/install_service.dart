import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'install_device.dart';

/// Whether and how to suggest adding EcoBasket to the Home Screen.
class InstallService extends ChangeNotifier {
  InstallService(this._device, this._prefs) {
    _device.listen(notifyListeners);
  }

  static const _dismissedKey = 'install_hint_dismissed_v1';

  final InstallDevice _device;
  final SharedPreferences _prefs;

  InstallWay get way => _device.way;
  bool get installed => _device.installed;
  bool get canPrompt => _device.canPrompt;

  /// There is something to offer: not installed yet, and the browser can
  /// install websites.
  bool get available =>
      !installed && (way != InstallWay.none || canPrompt);

  /// The hint on Home: on phones, until the person says "Not now".
  bool get showHomeHint =>
      available &&
      way.isMobile &&
      !(_prefs.getBool(_dismissedKey) ?? false);

  Future<void> dismissHint() async {
    await _prefs.setBool(_dismissedKey, true);
    notifyListeners();
  }

  /// Shows the browser's own install prompt. True if the person accepted.
  Future<bool> prompt() async {
    final accepted = await _device.prompt();
    notifyListeners();
    return accepted;
  }
}
