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

  /// The country of the device's language setting, such as Austria for
  /// "de-AT". Austria when the setting names no country we know.
  static Country fromLocale(Locale? locale) =>
      byCode(locale?.countryCode) ?? austria;
}
