import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'basket_store.dart';
import 'country_borders.dart';
import 'device_location.dart';

/// "Use my location": asks the browser for the position, finds the country
/// on the device and saves it. The position is not stored or sent anywhere;
/// only the country is kept. Says what happened in a short message.
Future<void> useMyLocation(BuildContext context) async {
  final store = context.read<BasketStore>();
  final messenger = ScaffoldMessenger.maybeOf(context);
  void say(String text) => messenger
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
        content: Text(text),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 4)));

  try {
    final position = await currentPosition();
    final borders = await CountryBorders.load();
    final country = borders.at(position.latitude, position.longitude);
    if (country == null) {
      say('We have no suggestions for where you are yet. '
          'You can pick a country in Settings.');
      return;
    }
    await store.setCountry(country);
    say('Suggestions now come from ${country.name}.');
  } on LocationException catch (e) {
    say(e.problem == LocationProblem.denied
        ? 'Location access is off for this website. Allow it in your '
            'browser settings, or pick a country in Settings.'
        : 'Couldn\'t find your location. You can pick a country in '
            'Settings.');
  }
}
