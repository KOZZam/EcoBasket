import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The pages search engines and AI assistants read (web/).
void main() {
  const site = 'https://ecobasket.acreative.at/';
  const public = {
    '': 'index.html',
    'about.html': 'about.html',
    'food-carbon-footprint.html': 'food-carbon-footprint.html',
  };
  String read(String file) => File('web/$file').readAsStringSync();
  String? first(String html, String pattern) =>
      RegExp(pattern).firstMatch(html)?[1];
  String plain(String html) => html
      .replaceAll(RegExp(r'<script[\s\S]*?</script>'), '')
      .replaceAll(RegExp(r'<[^>]+>'), '')
      .replaceAll(RegExp(r'\s+'), ' ');
  Map<String, dynamic> data(String html) => jsonDecode(first(html,
          r'<script type="application/ld\+json">([\s\S]*?)</script>')!)
      as Map<String, dynamic>;

  test('the sitemap lists exactly the public pages', () {
    final listed = RegExp('<loc>([^<]+)</loc>')
        .allMatches(read('sitemap.xml'))
        .map((match) => match[1]);
    expect(listed, unorderedEquals(public.keys.map((path) => '$site$path')));
    expect(read('robots.txt'), contains('Sitemap: ${site}sitemap.xml'));
  });

  public.forEach((path, file) {
    test('$file can be found and has its own title and description', () {
      final html = read(file);
      expect(html, isNot(contains('noindex')));
      expect(first(html, 'rel="canonical" href="([^"]+)"'), '$site$path');
      expect(first(html, '<title>([^<]+)</title>')!.length,
          inInclusiveRange(20, 60));
      expect(first(html, 'name="description" content="([^"]+)"')!.length,
          inInclusiveRange(70, 160));
      expect('<h1'.allMatches(html), hasLength(1));
      expect(data(html)['@context'], 'https://schema.org');
    });
  });

  test('the running app keeps the title of the page', () {
    final title = first(read('index.html'), '<title>([^<]+)</title>');
    expect(File('lib/main.dart').readAsStringSync(),
        contains("title: '$title'"));
  });

  test('the legal pages, with a home address, stay out of search results', () {
    for (final file in ['privacy.html', 'impressum.html']) {
      expect(read(file), contains('<meta name="robots" content="noindex">'));
    }
  });

  test('the logo leads to the homepage on every text page', () {
    for (final file in [...public.values, 'privacy.html', 'impressum.html']) {
      expect(read(file),
          matches(RegExp(r'<a[^>]* href="\./"><img src="icons/logo\.svg"')),
          reason: file);
    }
  });

  test('links between the pages lead somewhere', () {
    for (final file in [...public.values, 'privacy.html', 'impressum.html']) {
      for (final link
          in RegExp(r'href="([\w-]+\.html)"').allMatches(read(file))) {
        expect(File('web/${link[1]}').existsSync(), isTrue,
            reason: '$file links to ${link[1]}');
      }
    }
  });

  test('the answers given as data are the ones people see', () {
    final html = read('about.html');
    final text = plain(html);
    for (final question in data(html)['mainEntity'] as List) {
      expect(text, contains(question['name']));
      expect(text, contains(question['acceptedAnswer']['text']));
    }
  });
}
