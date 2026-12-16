/// The device's position and time zone, from the browser on the web.
/// Elsewhere there is nothing to ask, so both say so.
library;

export 'device_location_stub.dart'
    if (dart.library.js_interop) 'device_location_web.dart';

/// Why the position could not be found.
enum LocationProblem { denied, unavailable }

class LocationException implements Exception {
  const LocationException(this.problem);
  final LocationProblem problem;
}
