class Manufacturer {
  final int id;
  final String name;
  final String? country;

  Manufacturer({
    required this.id,
    required this.name,
    this.country,
  });

  factory Manufacturer.fromJson(Map<String, dynamic> json) {
    return Manufacturer(
      id: json['id'],
      name: json['manufacturer_name'],
      country: json['manufacturer_country'],
    );
  }
}

class Product {
  final int id;
  final String productName;
  final String barCode;
  final String? volume;
  final String? prodMadeOf;
  final String? productLabel;
  final String? packagingMaterial;
  final double productEmissions;
  final String? catName;
  final Manufacturer? manufacturer;

  Product({
    required this.id,
    required this.productName,
    required this.barCode,
    this.volume,
    this.prodMadeOf,
    this.productLabel,
    this.packagingMaterial,
    required this.productEmissions,
    this.catName,
    this.manufacturer,
  });

  factory Product.fromJson(Map<String, dynamic> json) {
    return Product(
      id: json['id'],
      productName: json['product_name'],
      barCode: json['bar_code'],
      volume: json['volume'],
      prodMadeOf: json['prod_made_of'],
      productLabel: json['product_label'],
      packagingMaterial: json['packaging_material'],
      productEmissions: (json['product_emissions'] ?? 0).toDouble(),
      catName: json['cat_name'],
      manufacturer: json['manufacturer'] != null
          ? Manufacturer.fromJson(json['manufacturer'])
          : null,
    );
  }
}

class SustainableAlternative {
  final int id;
  final int originalProductId;
  final int alternativeProductId;
  final double emissionsReduction;
  final Product? alternativeProduct;

  SustainableAlternative({
    required this.id,
    required this.originalProductId,
    required this.alternativeProductId,
    required this.emissionsReduction,
    this.alternativeProduct,
  });

  factory SustainableAlternative.fromJson(Map<String, dynamic> json) {
    return SustainableAlternative(
      id: json['id'],
      originalProductId: json['original_product_id'],
      alternativeProductId: json['alternative_product_id'],
      emissionsReduction: (json['emissions_reduction'] ?? 0).toDouble(),
      alternativeProduct: json['alternative_product'] != null
          ? Product.fromJson(json['alternative_product'])
          : null,
    );
  }
}



