import 'country.dart';
import 'packaging_part.dart';
import 'product.dart';
import 'product_facts.dart';

/// Where empty packaging goes in Austria.
enum DisposalPlace {
  yellowBin('Yellow bin or yellow bag (Gelbe Tonne, Gelber Sack)'),
  paperBin('Paper bin (Altpapier)'),
  clearGlass('Clear glass container (Weißglas)'),
  colouredGlass('Coloured glass container (Buntglas)'),

  /// Glass whose colour Open Food Facts doesn't have.
  anyGlass('Glass container: Weißglas for clear glass, Buntglas for '
      'coloured glass'),
  shop('Back to the shop');

  const DisposalPlace(this.label);

  final String label;
}

/// Why packaging that looks like paper goes in the yellow bin. When several
/// apply to one product, the page shows the last one in this order.
enum PaperWarning {
  coatedPaper('This packaging has a layer of plastic or metal. Put it in the '
      'yellow bin.'),
  carton('This carton has a thin layer of plastic inside. Put it in the '
      'yellow bin.'),
  cartonOrOuterBox('This carton has a thin layer of plastic inside. Put it in '
      'the yellow bin. Only an outer box around bottles goes in the paper '
      'bin.');

  const PaperWarning(this.text);

  static const title = 'Looks like paper, but isn\'t';

  final String text;
}

/// Which place each part of a product's packaging goes to, by the rules for
/// Austria. The sources are in [Links].
class Disposal {
  const Disposal._({
    required this.places,
    required this.warning,
    required this.tearTest,
    required this.depositNote,
    required this.unknown,
    required this.unknownParts,
  });

  /// The names of the parts that go to each place.
  final Map<DisposalPlace, Set<String>> places;
  final PaperWarning? warning;

  /// Cardboard that may be coated or not: the person has to try.
  final bool tearTest;

  /// A plastic bottle or drinks can, which may have the deposit logo.
  final bool depositNote;

  /// The material of at least one part, or of all packaging, isn't known.
  final bool unknown;

  /// The names of those parts, as far as Open Food Facts has them.
  final Set<String> unknownParts;

  /// The app has the sorting rules of Austria only.
  static bool hasRulesFor(Country country) =>
      country.code == Country.austria.code;

  factory Disposal.of(Product product) {
    // Products saved before the app asked for the parts have only tags. A tag
    // can name a shape, a material, or both ("en:1l-pet-bottle").
    final fromTags = product.packagingParts.isEmpty;
    final parts = fromTags
        ? [
            for (final tag in product.packaging)
              PackagingPart(shape: tag, material: tag)
          ]
        : product.packagingParts;
    final contents = _Contents.of(product);
    final outerBox = _isOuterBox(parts, fromTags: fromTags);

    final places = <DisposalPlace, Set<String>>{};
    final unknownParts = <String>{};
    var unknown = false;
    var tearTest = false;
    var depositNote = false;
    PaperWarning? warning;

    void put(DisposalPlace place, String name) =>
        (places[place] ??= {}).add(name);
    void warn(PaperWarning next) {
      if (warning == null || next.index > warning!.index) warning = next;
    }

    for (final part in parts) {
      final material = _Material.of(part.material);
      final shape = _Shape.of(part.shape);
      final name = _name(part, material, fromTags: fromTags);

      if (_goesBackToShop(part, material, shape)) {
        put(DisposalPlace.shop, name ?? 'Packaging');
        continue;
      }
      switch (material) {
        case null:
          // A tag without a material, such as "en:bottle", isn't a part.
          if (fromTags) continue;
          unknown = true;
          if (name != null) unknownParts.add(name);
        case _Material.paper:
          if (_words(part.shape).contains('label')) continue;
          if (contents == _Contents.other || outerBox == true) {
            put(DisposalPlace.paperBin, name!);
          } else if (contents == _Contents.maybeDry) {
            tearTest = true;
          } else {
            put(DisposalPlace.yellowBin, 'Carton');
            warn(outerBox == null
                ? PaperWarning.cartonOrOuterBox
                : PaperWarning.carton);
          }
        case _Material.coatedPaper:
          final carton =
              contents == _Contents.liquid && shape != _Shape.accessory;
          put(DisposalPlace.yellowBin, carton ? 'Carton' : name!);
          warn(carton ? PaperWarning.carton : PaperWarning.coatedPaper);
        case _Material.plastic || _Material.metal || _Material.composite:
          put(DisposalPlace.yellowBin, name!);
          if (_mayHaveDepositLogo(part, material, shape, contents,
              fromTags: fromTags)) {
            depositNote = true;
          }
        case _Material.clearGlass:
          put(DisposalPlace.clearGlass, name!);
        case _Material.colouredGlass:
          put(DisposalPlace.colouredGlass, name!);
        case _Material.glass:
          put(DisposalPlace.anyGlass, name!);
      }
    }

    return Disposal._(
      places: places,
      warning: warning,
      tearTest: tearTest,
      depositNote: depositNote,
      unknown: unknown || (places.isEmpty && !tearTest),
      unknownParts: unknownParts,
    );
  }

  /// Whether cardboard in [parts] is a box or sleeve around something else
  /// that holds the food or drink. Null when the parts don't tell.
  static bool? _isOuterBox(List<PackagingPart> parts,
      {required bool fromTags}) {
    var unclear = false;
    for (final part in parts) {
      final material = _Material.of(part.material);
      if (material == _Material.paper) continue;
      switch (_Shape.of(part.shape)) {
        case _Shape.vessel:
          return true;
        case _Shape.pack:
          // A brick or packet without a material can be the carton itself.
          if (material != null) return true;
        case _Shape.accessory:
          break;
        case null:
          // Among tags, "en:tetra-pak" and "en:cardboard" are one carton.
          if (material == null) break;
          if (fromTags && material == _Material.coatedPaper) break;
          unclear = true;
      }
    }
    return unclear ? null : false;
  }

  static bool _goesBackToShop(
      PackagingPart part, _Material? material, _Shape? shape) {
    if (material == _Material.paper || material == _Material.coatedPaper) {
      return false;
    }
    final marks = _words(part.recycling);
    if (marks.contains('deposit')) return true;
    // "Reuse" on a jar can also mean to keep it at home.
    return shape == _Shape.vessel &&
        _words(part.shape).contains('bottle') &&
        marks.any(const {'reuse', 'reusable'}.contains);
  }

  static bool _mayHaveDepositLogo(
      PackagingPart part, _Material material, _Shape? shape, _Contents contents,
      {required bool fromTags}) {
    final words = _words(part.shape);
    if (shape == _Shape.vessel) {
      return material == _Material.plastic
          ? words.any(const {'bottle', 'flask'}.contains)
          : material == _Material.metal &&
              contents == _Contents.liquid &&
              words.contains('can') &&
              !words.contains('food');
    }
    // Without a shape, a drink's plastic or metal can be its bottle or can.
    return shape == null &&
        (fromTags || part.shape == null) &&
        contents == _Contents.liquid &&
        material != _Material.composite;
  }

  /// "Bottle" for a part with a shape, else its material, else null.
  static String? _name(PackagingPart part, _Material? material,
      {required bool fromTags}) {
    final shape = part.shape;
    if (fromTags ||
        shape == null ||
        const {'en:packaging', 'en:unknown'}.contains(shape)) {
      return material?.label;
    }
    return ProductFacts.readableTag(shape);
  }
}

/// What the packaging holds, as far as it matters for cardboard.
enum _Contents {
  /// A drink or cream: its own carton is always coated.
  liquid,

  /// Can be liquid in a coated carton or dry in plain cardboard.
  maybeDry,
  other;

  static const _cream = {
    'en:creams',
    'en:plant-based-creams',
    'en:evaporated-milks',
    'en:coffee-milks',
    'en:condensed-milks',
    'en:half-milk-and-half-cream',
    'en:compound-dairy-creams',
    'en:ready-to-feed-baby-milks',
  };

  /// Liquid milk products: always a coated carton, even when sold by weight.
  static const _milks = {
    'en:milks',
    'en:soured-milks',
    'en:buttermilks',
    'en:kefir',
    'en:fermented-milk-drinks',
  };
  static const _drinks = {
    'en:beverages',
    'en:dairy-drinks',
    'en:coconut-milks-and-creams',
    'en:milk-substitutes',
    'en:plant-based-milk-alternatives',
  };

  /// Dry, although Open Food Facts lists most of them under drinks.
  static const _dryDrinks = {
    'en:capsules',
    'en:dehydrated-beverages',
    'en:dried-coffee-milks',
  };

  /// Iced tea and other ready-to-drink tea. Some also have "en:teas".
  static const _liquidTea = {
    'en:tea-based-beverages',
    'en:herbal-tea-beverages',
  };
  static const _soupsAndSauces = {'en:soups', 'en:broths', 'en:sauces'};

  static final _volume = RegExp(r'\d\s*(ml|cl|dl|l|liter|litre)\b');
  static final _weight = RegExp(r'\d\s*(g|gr|kg)\b');

  static _Contents of(Product product) {
    // Without categories, it can be a drink.
    if (product.categories.isEmpty) return maybeDry;
    // Dried coffee milk sits under evaporated milk, so dry comes first.
    if (product.categories.any(_dryDrinks.contains)) return maybeDry;
    if (product.categories.any(_cream.contains)) return liquid;
    if (product.categories.any(_milks.contains)) return liquid;
    if (product.categories.any(_drinks.contains)) {
      if (product.categories.contains('en:teas') &&
          !product.categories.any(_liquidTea.contains)) {
        return maybeDry;
      }
      // Other dry drinks, such as instant chicory, are sold by weight.
      final quantity = product.quantity?.toLowerCase() ?? '';
      final byWeight =
          _weight.hasMatch(quantity) && !_volume.hasMatch(quantity);
      return byWeight ? maybeDry : liquid;
    }
    if (product.categories.any(_soupsAndSauces.contains)) return maybeDry;
    return other;
  }
}

/// Whether a shape can hold food or drink.
enum _Shape {
  /// Holds it, whatever the material.
  vessel({
    'bottle',
    'flask',
    'can',
    'pot',
    'cup',
    'jar',
    'jug',
    'tumbler',
    'goblet',
  }),

  /// Holds it, but the same words are used for cartons.
  pack({'brick', 'packet', 'pouch', 'bag', 'sachet', 'capsule'}),

  /// Never holds it.
  accessory({
    'lid',
    'cap',
    'cork',
    'seal',
    'straw',
    'film',
    'label',
    'sleeve',
    'wrapper',
  });

  const _Shape(this._names);

  final Set<String> _names;

  /// Null when the shape is missing or says nothing, such as "en:packaging".
  static _Shape? of(String? tag) {
    final words = _words(tag);
    // "en:bottle-cap" is a cap, so accessories come first.
    for (final shape in const [accessory, vessel, pack]) {
      if (words.any(shape._names.contains)) return shape;
    }
    return null;
  }
}

/// The materials that the sorting rules tell apart.
enum _Material {
  plastic('Plastic'),
  metal('Metal'),
  composite('Mixed material'),
  coatedPaper('Coated paper'),
  paper('Paper or cardboard'),
  clearGlass('Glass'),
  colouredGlass('Glass'),
  glass('Glass');

  const _Material(this.label);

  final String label;

  static const _plastic = {
    'plastic',
    'plastics',
    'pet',
    'rpet',
    'pe',
    'hdpe',
    'ldpe',
    'pp',
    'ps',
    'pvc',
    'polyethylene',
    'polypropylene',
    'polystyrene',
  };
  static const _metal = {
    'metal',
    'metals',
    'aluminium',
    'aluminum',
    'steel',
    'steelplate',
    'tinplate',
  };
  static const _paper = {
    'paper',
    'cardboard',
    'paperboard',
    'fiberboard',
    'fibreboard',
    'carton',
    'pap',
  };

  /// Makers of drinks cartons, such as "en:tetra-pak" and "xx:elo-pak".
  static const _cartonMakers = {'tetra', 'tetrapak', 'elopak', 'pak'};

  /// "xx:81-c-pap" is the recycling code of a composite with paper.
  static const _coating = {'c', 'coated', 'waxed'};
  static const _clear = {'clear', 'transparent', 'colourless', 'colorless'};
  static const _coloured = {
    'coloured',
    'colored',
    'green',
    'brown',
    'amber',
    'blue',
  };

  /// Null when the material is missing or the rules don't cover it, such as
  /// cork.
  static _Material? of(String? tag) {
    final words = _words(tag);
    final layered = words.any(_plastic.contains) || words.any(_metal.contains);
    if (words.contains('glass')) {
      // No source says where glass mixed with another material goes.
      if (layered) return null;
      if (words.any(_coloured.contains)) return colouredGlass;
      return words.any(_clear.contains) ? clearGlass : glass;
    }
    if (words.any(_cartonMakers.contains)) return coatedPaper;
    if (words.any(_paper.contains)) {
      return layered || words.any(_coating.contains) ? coatedPaper : paper;
    }
    if (words.any(_plastic.contains)) return plastic;
    if (words.any(_metal.contains)) return metal;
    if (words.any(const {'composite', 'multilayer'}.contains)) {
      return composite;
    }
    return null;
  }
}

/// "en:pet-1-bottle" becomes {pet, 1, bottle}.
Set<String> _words(String? tag) => tag == null
    ? const {}
    : tag
        .substring(tag.indexOf(':') + 1)
        .toLowerCase()
        .split(RegExp('[^a-z0-9]+'))
        .toSet();
