import '../models/search_words.dart';
import '../models/country.dart';

/// Food words that complete [typed], most common first. They are part of the
/// app, so this sends nothing. German words only where German is spoken.
List<String> suggestWords(String typed, Country country, {int limit = 4}) {
  final text = _plain(typed.trim());
  if (text.length < 2) return const [];
  final starts = <String>[], contains = <String>[];
  for (final word in [
    if (country.searchLanguages.startsWith('de')) ...germanSearchWords,
    ...englishSearchWords,
  ]) {
    final plain = _plain(word);
    if (plain == text || starts.contains(word)) continue;
    if (plain.startsWith(text)) {
      starts.add(word);
    } else if (plain.contains(' $text') && !contains.contains(word)) {
      contains.add(word);
    }
  }
  return [...starts, ...contains].take(limit).toList();
}

/// "Müsli" and "musli" are the same for matching.
String _plain(String text) => text
    .toLowerCase()
    .replaceAll('ä', 'a')
    .replaceAll('ö', 'o')
    .replaceAll('ü', 'u')
    .replaceAll('ß', 'ss')
    .replaceAll('-', ' ');
