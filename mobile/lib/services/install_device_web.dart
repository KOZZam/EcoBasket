import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

import 'install_device.dart';

/// The browser this app runs in. index.html keeps the browser's install
/// offer in window.ecoInstallPrompt and announces changes with the
/// "ecoinstallchange" event.
InstallDevice browserInstallDevice() => _BrowserInstall();

class _BrowserInstall implements InstallDevice {
  _BrowserInstall()
      : way = installWayFor(web.window.navigator.userAgent,
            maxTouchPoints: web.window.navigator.maxTouchPoints);

  @override
  final InstallWay way;

  JSObject get _window => web.window as JSObject;

  @override
  bool get installed {
    if (_window.getProperty<JSAny?>('ecoInstalled'.toJS) != null) return true;
    if (web.window.matchMedia('(display-mode: standalone)').matches ||
        web.window.matchMedia('(display-mode: minimal-ui)').matches ||
        web.window.matchMedia('(display-mode: window-controls-overlay)')
            .matches) {
      return true;
    }
    // Safari on iPhone says so here when opened from the Home Screen.
    final standalone = (web.window.navigator as JSObject)
        .getProperty<JSAny?>('standalone'.toJS);
    return standalone?.dartify() == true;
  }

  JSObject? get _offer {
    final offer = _window.getProperty<JSAny?>('ecoInstallPrompt'.toJS);
    return offer.isUndefinedOrNull ? null : offer as JSObject;
  }

  @override
  bool get canPrompt => _offer != null;

  @override
  Future<bool> prompt() async {
    final offer = _offer;
    if (offer == null) return false;
    try {
      // The offer can only be used once.
      _window.setProperty('ecoInstallPrompt'.toJS, null);
      await offer.callMethod<JSPromise>('prompt'.toJS).toDart;
      final choice = await offer
          .getProperty<JSPromise<JSObject>>('userChoice'.toJS)
          .toDart;
      return choice.getProperty<JSString?>('outcome'.toJS)?.toDart ==
          'accepted';
    } catch (_) {
      return false;
    }
  }

  @override
  void listen(void Function() listener) {
    web.window.addEventListener(
        'ecoinstallchange', ((web.Event _) => listener()).toJS);
    // Opening or leaving the installed app in the same tab.
    web.window
        .matchMedia('(display-mode: standalone)')
        .addEventListener('change', ((web.Event _) => listener()).toJS);
  }
}
