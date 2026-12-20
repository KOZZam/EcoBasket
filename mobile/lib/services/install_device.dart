/// What the browser can tell about installing EcoBasket as an app.
/// Outside the web version there is nothing to install, so it says so.
library;

export 'install_device_stub.dart'
    if (dart.library.js_interop) 'install_device_web.dart';

/// How this device and browser add a website as an app.
enum InstallWay {
  /// Can't be installed here, for example Firefox on a computer.
  none,

  /// Safari on iPhone or iPad: Share › Add to Home Screen.
  iosSafari,

  /// Chrome, Edge or Firefox on iPhone or iPad: also through Share.
  iosOtherBrowser,

  /// Chrome, Samsung Internet, Firefox or Edge on Android.
  android,

  /// Chrome or Edge on a computer.
  desktopChromium,

  /// Safari on a Mac: File › Add to Dock.
  macSafari,
}

extension InstallWayPlace on InstallWay {
  /// Phones and tablets, where the app goes on the Home Screen.
  bool get isMobile =>
      this == InstallWay.iosSafari ||
      this == InstallWay.iosOtherBrowser ||
      this == InstallWay.android;
}

/// Works out the install way from the browser's user agent. Kept apart
/// from the browser so it can be tested.
InstallWay installWayFor(String userAgent, {int maxTouchPoints = 0}) {
  final ua = userAgent;
  // iPads ask for desktop pages and say "Macintosh", but have touch.
  final ios = RegExp(r'iPhone|iPad|iPod').hasMatch(ua) ||
      (ua.contains('Macintosh') && maxTouchPoints > 1);
  if (ios) {
    return RegExp(r'CriOS|FxiOS|EdgiOS|OPiOS|GSA/').hasMatch(ua)
        ? InstallWay.iosOtherBrowser
        : InstallWay.iosSafari;
  }
  if (ua.contains('Android')) return InstallWay.android;
  if (ua.contains('Firefox/')) return InstallWay.none;
  if (RegExp(r'Chrome/|Chromium/|Edg/').hasMatch(ua)) {
    return InstallWay.desktopChromium;
  }
  if (ua.contains('Macintosh') && ua.contains('Safari/')) {
    return InstallWay.macSafari;
  }
  return InstallWay.none;
}

/// The browser side of installing, so the app can be tested without one.
abstract class InstallDevice {
  InstallWay get way;

  /// Already opened as an installed app, from the Home Screen or Dock.
  bool get installed;

  /// The browser offers its own install prompt (Chrome and Edge).
  bool get canPrompt;

  /// Shows the browser's install prompt. True if the person accepted.
  Future<bool> prompt();

  /// Calls [listener] when [installed] or [canPrompt] change.
  void listen(void Function() listener);
}
