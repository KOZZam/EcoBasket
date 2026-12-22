import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

/// Calls window.goatcounter.count, which index.html loads from
/// gc.zgo.at. Does nothing when the script is missing, for example
/// blocked by an ad blocker or not loaded yet. On localhost GoatCounter
/// itself sends nothing.
void sendToGoatCounter(String path) {
  try {
    final counter =
        (web.window as JSObject).getProperty<JSAny?>('goatcounter'.toJS);
    if (counter.isUndefinedOrNull) return;
    final goatcounter = counter as JSObject;
    final count = goatcounter.getProperty<JSAny?>('count'.toJS);
    if (count.isUndefinedOrNull || !count.typeofEquals('function')) return;
    final vars = JSObject()
      ..setProperty('path'.toJS, path.toJS)
      ..setProperty('title'.toJS, path.toJS)
      ..setProperty('event'.toJS, true.toJS);
    goatcounter.callMethod<JSAny?>('count'.toJS, vars);
  } catch (_) {
    // Counting is optional.
  }
}
