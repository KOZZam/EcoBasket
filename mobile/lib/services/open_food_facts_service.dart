import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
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
  OpenFoodFactsService({http.Client? client})
      : _client = client ?? http.Client();

  final http.Client _client;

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
        // Browsers don't let pages set User-Agent; Open Food Facts accepts
        // X-User-Agent from web apps instead.
        (kIsWeb ? 'X-User-Agent' : 'User-Agent'): ApiConfig.userAgent,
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

  void close() => _client.close();
}
