/// One part of a product's packaging, such as a bottle or its cap, as
/// Open Food Facts records it in `packagings`.
class PackagingPart {
  const PackagingPart({this.shape, this.material, this.recycling});

  /// Open Food Facts tags such as "en:bottle", "en:clear-glass" and
  /// "en:deposit-refunds". Null when Open Food Facts doesn't have them.
  final String? shape;
  final String? material;
  final String? recycling;

  /// Reads `packagings` from Open Food Facts, or the parts saved on the
  /// phone. Anything that isn't a part is left out.
  static List<PackagingPart> listFrom(Object? raw) => [
        if (raw is List)
          for (final part in raw)
            if (part is Map)
              PackagingPart(
                shape: _tag(part['shape']),
                material: _tag(part['material']),
                recycling: _tag(part['recycling']),
              ),
      ];

  Map<String, dynamic> toJson() =>
      {'shape': shape, 'material': material, 'recycling': recycling};

  /// API v3 sends `{"id": "en:bottle"}`; API v2 and saved parts have
  /// "en:bottle".
  static String? _tag(Object? raw) {
    final tag = raw is Map ? raw['id'] : raw;
    return tag is String && tag.isNotEmpty ? tag : null;
  }
}
