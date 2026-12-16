import 'device_location.dart';

/// Not available outside the web version.
Future<({double latitude, double longitude})> currentPosition() async =>
    throw const LocationException(LocationProblem.unavailable);

/// Not available outside the web version.
String? deviceTimeZone() => null;
