import 'dart:ui';

/// A country to look for better choices in: products Open Food Facts lists
/// as sold there.
class Country {
  const Country(this.code, this.name, this.tag);

  /// ISO 3166 code, as in a locale such as "de-AT".
  final String code;
  final String name;

  /// The Open Food Facts country tag, such as "en:austria".
  final String tag;

  static const austria = Country('AT', 'Austria', 'en:austria');

  /// The languages to search product names in, English always included.
  String get searchLanguages => switch (code) {
        'AT' || 'DE' => 'de,en',
        'CH' => 'de,fr,it,en',
        'LU' => 'de,fr,en',
        'BE' => 'nl,fr,en',
        'CA' => 'en,fr',
        'FR' => 'fr,en',
        'IT' => 'it,en',
        'ES' => 'es,en',
        'PT' => 'pt,en',
        'NL' => 'nl,en',
        'PL' => 'pl,en',
        'CZ' => 'cs,en',
        'SK' => 'sk,en',
        'HU' => 'hu,en',
        'SI' => 'sl,en',
        'HR' => 'hr,en',
        'DK' => 'da,en',
        'FI' => 'fi,sv,en',
        'SE' => 'sv,en',
        'NO' => 'nb,en',
        'RO' => 'ro,en',
        'UA' => 'uk,en',
        _ => 'en',
      };

  /// Countries with many products on Open Food Facts, Austria and its
  /// neighbours first.
  static const all = [
    austria,
    Country('DE', 'Germany', 'en:germany'),
    Country('CH', 'Switzerland', 'en:switzerland'),
    Country('IT', 'Italy', 'en:italy'),
    Country('CZ', 'Czechia', 'en:czech-republic'),
    Country('SK', 'Slovakia', 'en:slovakia'),
    Country('HU', 'Hungary', 'en:hungary'),
    Country('SI', 'Slovenia', 'en:slovenia'),
    Country('BE', 'Belgium', 'en:belgium'),
    Country('HR', 'Croatia', 'en:croatia'),
    Country('DK', 'Denmark', 'en:denmark'),
    Country('FI', 'Finland', 'en:finland'),
    Country('FR', 'France', 'en:france'),
    Country('IE', 'Ireland', 'en:ireland'),
    Country('LU', 'Luxembourg', 'en:luxembourg'),
    Country('NL', 'Netherlands', 'en:netherlands'),
    Country('NO', 'Norway', 'en:norway'),
    Country('PL', 'Poland', 'en:poland'),
    Country('PT', 'Portugal', 'en:portugal'),
    Country('RO', 'Romania', 'en:romania'),
    Country('ES', 'Spain', 'en:spain'),
    Country('SE', 'Sweden', 'en:sweden'),
    Country('UA', 'Ukraine', 'en:ukraine'),
    Country('GB', 'United Kingdom', 'en:united-kingdom'),
    Country('CA', 'Canada', 'en:canada'),
    Country('US', 'United States', 'en:united-states'),
  ];

  /// The country with this [code], or null.
  static Country? byCode(String? code) {
    for (final country in all) {
      if (country.code == code?.toUpperCase()) return country;
    }
    return null;
  }

  /// Time zones that belong to one country in [all].
  static const _timeZones = {
    'Europe/Vienna': 'AT',
    'Europe/Berlin': 'DE',
    'Europe/Busingen': 'DE',
    'Europe/Zurich': 'CH',
    'Europe/Rome': 'IT',
    'Europe/Prague': 'CZ',
    'Europe/Bratislava': 'SK',
    'Europe/Budapest': 'HU',
    'Europe/Ljubljana': 'SI',
    'Europe/Brussels': 'BE',
    'Europe/Zagreb': 'HR',
    'Europe/Copenhagen': 'DK',
    'Europe/Helsinki': 'FI',
    'Europe/Paris': 'FR',
    'Europe/Dublin': 'IE',
    'Europe/Luxembourg': 'LU',
    'Europe/Amsterdam': 'NL',
    'Europe/Oslo': 'NO',
    'Europe/Warsaw': 'PL',
    'Europe/Lisbon': 'PT',
    'Atlantic/Madeira': 'PT',
    'Atlantic/Azores': 'PT',
    'Europe/Bucharest': 'RO',
    'Europe/Madrid': 'ES',
    'Atlantic/Canary': 'ES',
    'Africa/Ceuta': 'ES',
    'Europe/Stockholm': 'SE',
    'Europe/Kyiv': 'UA',
    'Europe/Kiev': 'UA',
    'Europe/London': 'GB',
    'America/New_York': 'US',
    'America/Chicago': 'US',
    'America/Denver': 'US',
    'America/Phoenix': 'US',
    'America/Los_Angeles': 'US',
    'America/Anchorage': 'US',
    'America/Detroit': 'US',
    'Pacific/Honolulu': 'US',
    'America/Toronto': 'CA',
    'America/Vancouver': 'CA',
    'America/Edmonton': 'CA',
    'America/Winnipeg': 'CA',
    'America/Halifax': 'CA',
    'America/St_Johns': 'CA',
    'America/Regina': 'CA',
  };

  /// The country of a time zone such as "Europe/Vienna", or null when it
  /// isn't one country in [all] (or the time zone is unknown).
  static Country? fromTimeZone(String? timeZone) =>
      byCode(_timeZones[timeZone]);

  /// The country of the device's language setting, such as Austria for
  /// "de-AT". Austria when the setting names no country we know.
  static Country fromLocale(Locale? locale) =>
      byCode(locale?.countryCode) ?? austria;
}
