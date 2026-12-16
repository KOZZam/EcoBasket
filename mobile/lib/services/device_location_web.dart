import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

import 'device_location.dart';

/// Asks the browser for the position once. The browser shows its own
/// permission prompt the first time.
Future<({double latitude, double longitude})> currentPosition() {
  final done = Completer<({double latitude, double longitude})>();
  try {
    web.window.navigator.geolocation.getCurrentPosition(
      (web.GeolocationPosition position) {
        done.complete((
          latitude: position.coords.latitude,
          longitude: position.coords.longitude,
        ));
      }.toJS,
      (web.GeolocationPositionError error) {
        done.completeError(LocationException(error.code == 1
            ? LocationProblem.denied
            : LocationProblem.unavailable));
      }.toJS,
      // A rough position is enough to know the country, and faster.
      web.PositionOptions(
          enableHighAccuracy: false, timeout: 15000, maximumAge: 3600000),
    );
  } catch (_) {
    done.completeError(const LocationException(LocationProblem.unavailable));
  }
  return done.future;
}

/// The time zone set on the device, such as "Europe/Vienna".
String? deviceTimeZone() {
  try {
    final intl = globalContext.getProperty<JSObject>('Intl'.toJS);
    final format = intl.callMethod<JSObject>('DateTimeFormat'.toJS);
    final options = format.callMethod<JSObject>('resolvedOptions'.toJS);
    return options.getProperty<JSString?>('timeZone'.toJS)?.toDart;
  } catch (_) {
    return null;
  }
}
