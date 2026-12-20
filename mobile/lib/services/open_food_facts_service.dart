import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../models/country.dart';
import '../models/green_score.dart';
import '../models/product.dart';

/// Why a product lookup failed. Each case gets its own message on screen.
sealed class LookupException implements Exception {
  const LookupException();
}

/// Open Food Facts has no product with this barcode, or none with a name.
class ProductNotFound extends LookupException {
  final String barcode;
  const ProductNotFound(this.barcode);
}

/// The phone could not reach Open Food Facts.
class NoConnection extends LookupException {
  const NoConnection();
}

/// Open Food Facts allows 15 product lookups a minute per phone.
class TooManyRequests extends LookupException {
  const TooManyRequests();
}

/// Anything else: a server error or a response the app can't read.
class LookupFailed extends LookupException {
  final String detail;
  const LookupFailed(this.detail);
}

/// Looks up products directly in Open Food Facts, using API v3.
class OpenFoodFactsService {
  OpenFoodFactsService({http.Client? client, DateTime Function()? now})
      : _client = client ?? http.Client(),
        _now = now ?? DateTime.now;

  final http.Client _client;
  final DateTime Function() _now;

  Uri productUri(String barcode) => Uri.parse(ApiConfig.offBaseUrl).replace(
        path: '/api/v3/product/${Uri.encodeComponent(barcode)}',
        queryParameters: {'fields': Product.openFoodFactsFields.join(',')},
      );

  /// Returns the product for [barcode], or throws a [LookupException].
  Future<Product> lookUp(String barcode) async {
    final code = barcode.trim();
    if (code.isEmpty) throw ProductNotFound(barcode);

    final http.Response response;
    try {
      response = await _client.get(productUri(code), headers: {
        ..._headers,
        ...ApiConfig.offStagingAuth,
      }).timeout(ApiConfig.timeout);
    } on TimeoutException {
      throw const NoConnection();
    } on http.ClientException {
      throw const NoConnection();
    }

    switch (response.statusCode) {
      case 404:
        throw ProductNotFound(code);
      case 429:
        throw const TooManyRequests();
      case 200:
        break;
      default:
        throw LookupFailed('HTTP ${response.statusCode}');
    }

    final Object? body;
    try {
      body = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw const LookupFailed('Response is not JSON');
    }
    if (body is! Map<String, dynamic>) {
      throw const LookupFailed('Unexpected response');
    }
    final off = body['product'];
    if (body['status'] == 'failure' || off is! Map<String, dynamic>) {
      throw ProductNotFound(code);
    }

    final product = Product.fromOpenFoodFacts(off, barcode: code);
    if (product == null) throw ProductNotFound(code);
    return product;
  }

  Map<String, String> get _headers => {
        // Browsers don't let pages set User-Agent; Open Food Facts accepts
        // X-User-Agent from web apps instead.
        (kIsWeb ? 'X-User-Agent' : 'User-Agent'): ApiConfig.userAgent,
      };

  Uri searchUri(String query, {String? sortBy, String? languages}) =>
      Uri.parse(ApiConfig.searchUrl).replace(
        queryParameters: {
          'q': query,
          'page_size': '20',
          'fields':
              'code,product_name,brands,image_front_url,environmental_score_grade',
          if (sortBy != null) 'sort_by': sortBy,
          if (languages != null) 'langs': languages,
        },
      );

  /// What to ask the search service for [text], or null when [text] has
  /// nothing to search for. The last word can be unfinished: "haferm" finds
  /// Hafermilch. Products sold in [country] come first.
  static String? nameQuery(String text, Country country) {
    // These characters and words have a meaning in the search language.
    final words = text
        .toLowerCase()
        .replaceAll(RegExp(r'[+\-!(){}\[\]^"~*?:\\/|<>=,;]|&&'), ' ')
        .split(RegExp(r'\s+'))
        .where((w) => w.contains(RegExp(r'[\p{L}\p{N}]', unicode: true)))
        .toList();
    if (words.isEmpty) return null;
    final last = words.removeLast();
    return [
      ...words,
      _barcode.hasMatch(last) ? last : '($last OR $last*)',
      '(countries:"${country.tag}"^5 OR countries:*)',
    ].join(' ');
  }

  static final _barcode = RegExp(r'^\d{8,14}$');

  final _searchCache = <String, Future<List<SearchHit>>>{};

  /// Finds products by name. Results have no score: open one with [lookUp].
  /// Throws a [LookupException] when the search fails.
  Future<List<SearchHit>> search(String text,
      {Country country = Country.austria}) {
    final query = nameQuery(text, country);
    if (query == null) return Future.value(const []);
    // Keeps the request, not only its answer, so pressing search while the
    // same words are being looked up doesn't ask twice.
    final cached = _searchCache[query];
    if (cached != null) return cached;
    final hits = _search(searchUri(query, languages: country.searchLanguages));
    _searchCache[query] = hits;
    hits.then((_) {}, onError: (_) {
      _searchCache.remove(query);
    });
    return hits;
  }

  /// [search] for words that are still being typed. Null when it would use up
  /// the searches Open Food Facts allows; pressing search still works then.
  Future<List<SearchHit>?> searchWhileTyping(String text,
      {Country country = Country.austria}) async {
    final query = nameQuery(text, country);
    if (query == null) return null;
    if (!_searchCache.containsKey(query)) {
      final minuteAgo = _now().subtract(const Duration(minutes: 1));
      _searchTimes.removeWhere((t) => t.isBefore(minuteAgo));
      if (_searchTimes.length >= maxSearchesWhileTyping) return null;
    }
    return search(text, country: country);
  }

  /// Of the 10 searches a minute, typing leaves a few for pressing search and
  /// for better choices.
  static const maxSearchesWhileTyping = 6;

  /// When the last searches of any kind were sent.
  final _searchTimes = <DateTime>[];

  final _betterChoicesCache = <String, List<SearchHit>>{};

  /// Up to [limit] products in the same category as [product], sold in
  /// [country], with a better Green-Score: best grade first, then the
  /// most scanned. Tries the most specific category first, then the one
  /// above it. Empty for A+ products and products without a category.
  /// Throws a [LookupException] when the search fails.
  Future<List<SearchHit>> betterChoices(Product product, Country country,
      {int limit = 5}) async {
    // Every grade above the product's; A+, A and B for unrated products.
    final better = [
      for (final grade in GreenScore.values)
        if (grade.isRated &&
            (product.greenScore.isRated
                ? grade.index < product.greenScore.index
                : grade.isGoodChoice))
          grade,
    ];
    final categories = product.categories
        .where((t) => t.startsWith('en:') && !t.contains('"'))
        .toList()
        .reversed
        .take(2);
    if (better.isEmpty || categories.isEmpty) return const [];

    for (final category in categories) {
      final key = '$category|${country.tag}|${better.length}';
      final cached = _betterChoicesCache[key];
      final hits = cached ??
          await _search(searchUri(
            'categories:"$category" AND countries:"${country.tag}" AND '
            'environmental_score_grade:(${better.map((g) => g.code).join(' OR ')})',
            sortBy: '-popularity_key',
          ));
      _betterChoicesCache[key] = hits;
      final choices = hits
          .where((h) => h.barcode != product.barcode && h.score.isRated)
          .toList();
      if (choices.isEmpty) continue;
      // Best grade first; within a grade, keep the most-scanned order.
      final rank = {for (final (i, hit) in choices.indexed) hit: i};
      choices.sort((a, b) {
        final byGrade = a.score.index.compareTo(b.score.index);
        return byGrade != 0 ? byGrade : rank[a]!.compareTo(rank[b]!);
      });
      return choices.take(limit).toList();
    }
    return const [];
  }

  Future<List<SearchHit>> _search(Uri uri) async {
    _searchTimes.add(_now());
    final http.Response response;
    try {
      response =
          await _client.get(uri, headers: _headers).timeout(ApiConfig.timeout);
    } on TimeoutException {
      throw const NoConnection();
    } on http.ClientException {
      throw const NoConnection();
    }
    if (response.statusCode == 429) throw const TooManyRequests();
    if (response.statusCode != 200) {
      throw LookupFailed('HTTP ${response.statusCode}');
    }
    final Object? body;
    try {
      body = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw const LookupFailed('Response is not JSON');
    }
    final hits = body is Map<String, dynamic> ? body['hits'] : null;
    if (hits is! List) throw const LookupFailed('Unexpected response');
    return [
      for (final hit in hits)
        if (hit is Map<String, dynamic>) SearchHit.fromJson(hit),
    ].whereType<SearchHit>().toList();
  }

  void close() => _client.close();
}

/// One search result: enough to list it, not its score.
class SearchHit {
  final String barcode;
  final String name;
  final String? brand;
  final String? imageUrl;

  /// Only filled for [OpenFoodFactsService.betterChoices]; plain search
  /// results are not scored.
  final GreenScore score;

  const SearchHit(
      {required this.barcode,
      required this.name,
      this.brand,
      this.imageUrl,
      this.score = GreenScore.unknown});

  /// Null when the hit has no barcode or name.
  static SearchHit? fromJson(Map<String, dynamic> json) {
    final code = json['code'];
    final name = json['product_name'];
    if (code is! String || code.isEmpty) return null;
    if (name is! String || name.trim().isEmpty) return null;
    final image = json['image_front_url'];
    return SearchHit(
      barcode: code,
      name: name.trim(),
      brand: _brand(json['brands']),
      imageUrl: image is String && image.isNotEmpty ? image : null,
      score: _score(json['environmental_score_grade']),
    );
  }

  /// The search service sends the grade as "b" or as ["b"].
  static GreenScore _score(Object? raw) =>
      GreenScore.parse(raw is List && raw.isNotEmpty ? raw.first : raw);

  /// Brands come as tags like "xx:edeka" and "xx:Edeka Bio My Veggie".
  /// Shows the first one with capitals, as it was typed, else the first.
  static String? _brand(Object? brands) {
    final names = [
      if (brands is List)
        for (final b in brands)
          if (b is String && b.isNotEmpty) b.substring(b.indexOf(':') + 1),
      if (brands is String && brands.isNotEmpty) brands.split(',').first,
    ].map((b) => b.trim()).where((b) => b.isNotEmpty).toList();
    if (names.isEmpty) return null;
    return names.firstWhere((b) => b != b.toLowerCase(),
        orElse: () => names.first);
  }
}
