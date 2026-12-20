import 'dart:convert';
import 'dart:io';

import 'package:ecobasket/models/basket.dart';
import 'package:ecobasket/models/country.dart';
import 'package:ecobasket/models/product.dart';
import 'package:ecobasket/screens/product_detail_screen.dart';
import 'package:ecobasket/screens/profile_screen.dart';
import 'package:ecobasket/services/account_service.dart';
import 'package:ecobasket/services/basket_store.dart';
import 'package:ecobasket/services/install_service.dart';
import 'package:ecobasket/services/open_food_facts_service.dart';
import 'package:ecobasket/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const yellow = 'Yellow bin or yellow bag (Gelbe Tonne, Gelber Sack)';
const paper = 'Paper bin (Altpapier)';
const coloured = 'Coloured glass container (Buntglas)';
const shop = 'Back to the shop';
const warning = 'Looks like paper, but isn\'t';
const cartonText = 'This carton has a thin layer of plastic inside. Put it in '
    'the yellow bin.';
const outerBoxText = 'Only an outer box around bottles goes in the paper bin.';
const tearTitle = 'Paper or coated carton? Try to tear it';
const depositText = 'Look for the deposit logo';
const unknownText = 'The packaging material is not known';
const guideLink = 'Open the sorting guide';
const guideRow = 'Clear glass container (Weißglas)';

/// A part as Open Food Facts API v3 sends it.
Map<String, dynamic> part(String? shape, String? material,
        [String? recycling]) =>
    {
      if (shape != null) 'shape': {'id': shape},
      if (material != null) 'material': {'id': material},
      if (recycling != null) 'recycling': {'id': recycling},
    };

Product product(List<Map<String, dynamic>> parts,
        {List<String> categories = const ['en:beverages'],
        List<String> tags = const [],
        String? quantity}) =>
    Product.fromOpenFoodFacts({
      'product_name': 'Test',
      'packagings': parts,
      'packaging_tags': tags,
      'categories_tags': categories,
      'quantity': quantity,
    }, barcode: '1')!;

const milk = ['en:dairies', 'en:milks'];

// Categories with every ancestor, as Open Food Facts returns them.
const drink = ['en:beverages-and-beverages-preparations', 'en:beverages'];
const plantDrink = [
  'en:plant-based-foods-and-beverages',
  ...drink,
  'en:plant-based-beverages',
];
const tea = [...plantDrink, 'en:hot-beverages', 'en:teas'];
const teaBags = [...tea, 'en:teas-in-tea-bags'];
const coffeeCapsules = [
  'en:plant-based-foods-and-beverages',
  'en:plant-based-foods',
  ...drink,
  'en:hot-beverages',
  'en:coffees',
  'en:beverage-preparations',
  'en:capsules',
  'en:coffee-capsules',
];
const milkPowder = [
  'en:dairies',
  'en:milks-liquid-and-powder',
  ...drink,
  'en:dried-products',
  'en:dried-products-to-be-rehydrated',
  'en:dehydrated-beverages',
  'en:milk-powders',
];
const icedTeaWithTea = [...tea, 'en:tea-based-beverages', 'en:iced-teas'];
const instantChicory = [
  ...plantDrink,
  'en:beverage-preparations',
  'en:instant-beverages',
  'en:instant-coffee-substitutes',
  'en:instant-chicory',
];

Map<String, dynamic> fixture(String barcode) => jsonDecode(
        File('test/fixtures/off_$barcode.json').readAsStringSync())['product']
    as Map<String, dynamic>;

final milkCarton = Product.fromOpenFoodFacts(fixture('4099200029153'),
    barcode: '4099200029153')!;

Future<BasketStore> storeIn(Country country) async {
  SharedPreferences.setMockInitialValues({});
  SharedPreferences.resetStatic();
  final store = await BasketStore.load();
  await store.setCountry(country);
  return store;
}

Future<void> open(WidgetTester tester, Widget screen,
    {Country country = Country.austria,
    Size size = const Size(400, 4000)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final store = await storeIn(country);
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: store),
      ChangeNotifierProvider(create: (_) => AccountService(store, null)),
      ChangeNotifierProvider<InstallService?>.value(value: null),
    ],
    child: MaterialApp(theme: buildAppTheme(), home: screen),
  ));
  await tester.pumpAndSettle();
}

ProductDetailScreen page(Product product) => ProductDetailScreen(
    product: product,
    service: OpenFoodFactsService(
        client: MockClient((_) async => http.Response('{}', 500))));

String textOnScreen(WidgetTester tester) => [
      for (final text in tester.widgetList<RichText>(find.byType(RichText)))
        text.text.toPlainText(),
    ].join('\n');

Future<String> pageText(WidgetTester tester, Product product,
    {Country country = Country.austria}) async {
  await open(tester, page(product), country: country);
  return textOnScreen(tester);
}

/// The whole section names no paper bin, in any wording.
final namesPaperBin =
    contains(RegExp('paper bin|altpapier', caseSensitive: false));

void expectCarton(String text) {
  expect(text, contains(warning));
  expect(text, contains(cartonText));
  expect(text, contains('$yellow\nCarton'));
  expect(text, isNot(namesPaperBin));
}

void main() {
  group('the page names the place for each part', () {
    testWidgets('AC-1: the saved milk carton and a plastic pack',
        (tester) async {
      expectCarton(await pageText(tester, milkCarton));
      final cheese = Product.fromOpenFoodFacts(fixture('4099200020136'),
          barcode: '4099200020136')!;
      final text = await pageText(tester, cheese);
      expect(text, contains('$yellow\nPlastic'));
      expect(text, isNot(contains(depositText)));
    });

    testWidgets('AC-2: 90169250, green glass with a metal lid', (tester) async {
      final text = await pageText(
          tester,
          product([
            part('en:bottle', 'en:green-glass'),
            part('en:lid', 'en:metal'),
          ]));
      expect(text, contains('$coloured\nBottle'));
      expect(text, contains('$yellow\nLid'));
      expect(find.text('Official rules: oesterreich.gv.at (in German)'),
          findsOneWidget);
    });

    testWidgets('AC-2: 9100000155982, a deposit bottle', (tester) async {
      final text = await pageText(
          tester,
          product([
            part('en:bottle', 'en:clear-glass', 'en:deposit-refunds'),
            part('en:bottle-cap', null),
          ], categories: milk));
      expect(text, contains('$shop\nBottle'));
      expect(text, contains('not known for: Bottle cap'));
    });

    testWidgets('AC-2: 4056489644835, a plastic bottle', (tester) async {
      final text = await pageText(
          tester,
          product([
            part('en:bottle', 'en:pet-1-polyethylene-terephthalate'),
            part('en:bottle-cap', 'en:hdpe-2-high-density-polyethylene'),
          ]));
      expect(text, contains('$yellow\nBottle, Bottle cap'));
      expect(text, contains(depositText));
    });

    for (final (name, parts, expected) in [
      (
        'a reusable bottle of mixed material (9010158012160)',
        [part('en:bottle', 'en:glass-aluminium', 'en:reuse')],
        '$shop\nBottle'
      ),
      (
        'glass without a colour',
        [part('en:jar', 'en:glass')],
        'Weißglas for clear glass, Buntglas for coloured glass\nJar'
      ),
      (
        'clear glass',
        [part('en:jar', 'en:clear-glass')],
        'Clear glass container (Weißglas)\nJar'
      ),
      (
        'a multilayer composite without paper',
        [part('en:pouch', 'en:multilayer-composite')],
        '$yellow\nPouch'
      ),
    ]) {
      testWidgets(name, (tester) async {
        final text = await pageText(tester, product(parts));
        expect(text, contains(expected));
        expect(text, isNot(contains(warning)));
      });
    }

    testWidgets('a drinks can has the deposit note, a food can does not',
        (tester) async {
      expect(await pageText(tester, product([part('en:can', 'en:aluminium')])),
          contains(depositText));
      expect(
          await pageText(
              tester,
              product([part('en:food-can', 'en:metal')],
                  categories: ['en:canned-foods'])),
          isNot(contains(depositText)));
    });

    testWidgets('a drink without a shape has the deposit note, a cup does not',
        (tester) async {
      expect(await pageText(tester, product([part(null, 'en:plastic')])),
          contains(depositText));
      expect(
          await pageText(
              tester,
              product([
                part('en:pot', 'en:plastic'),
                part('de:Siegeldeckel', 'en:aluminium'),
              ])),
          isNot(contains(depositText)));
    });
  });

  group('AC-3: cartons of drinks and cream are never paper', () {
    for (final (name, categories, parts) in [
      ('9100000255248', milk, [part('en:brick', 'en:tetra-pak')]),
      ('20107345', milk, [part('en:packet', 'en:elopak')]),
      ('9100000863689', milk, [part('en:packet', 'xx:81-c-pap')]),
      ('9100000705163', milk, [part(null, 'en:cardboard')]),
      (
        '9100000027098',
        milk,
        [
          part('en:packet', 'en:fsc-paper'),
          part('en:lid', 'en:hdpe-2-high-density-polyethylene'),
        ]
      ),
      ('90087011', ['en:beverages'], [part('en:brick', 'en:cardboard')]),
      ('a cream', ['en:dairies', 'en:creams'], [part(null, 'en:cardboard')]),
      for (final (name, categories) in [
        (
          'coffee milk',
          ['en:dairies', 'en:evaporated-milks', 'en:coffee-milks']
        ),
        ('coffee milk, child name only', ['en:coffee-milks']),
        ('evaporated milk', ['en:dairies', 'en:evaporated-milks']),
        ('condensed milk', ['en:dairies', 'en:condensed-milks']),
        (
          'soured milk',
          [
            'en:dairies',
            'en:fermented-foods',
            'en:fermented-milk-products',
            'en:soured-milks'
          ]
        ),
        (
          'buttermilk',
          [
            'en:dairies',
            'en:fermented-foods',
            'en:fermented-milk-products',
            'en:soured-milks',
            'en:buttermilks'
          ]
        ),
        (
          'half milk and half cream',
          ['en:dairies', 'en:half-milk-and-half-cream']
        ),
        (
          'UHT compound dairy cream',
          ['en:dairies', 'en:compound-dairy-creams']
        ),
        (
          'ready-to-feed baby milk',
          [
            'en:baby-foods',
            'en:infant-formulas',
            'en:baby-milks',
            'en:ready-to-feed-baby-milks'
          ]
        ),
        (
          'ready-to-feed baby milk, child name only',
          ['en:ready-to-feed-baby-milks']
        ),
        (
          'coconut milk',
          [
            'en:plant-based-foods-and-beverages',
            'en:plant-based-foods',
            'en:fruit-based-foods-and-beverages',
            'en:fruit-based-foods',
            'en:fruits-and-vegetables-based-foods',
            'en:coconuts-and-their-products',
            'en:coconut-milks-and-creams'
          ]
        ),
      ])
        (name, categories, [part(null, 'en:cardboard')]),
      (
        'iced tea that also has a tea category',
        icedTeaWithTea,
        [part(null, 'en:cardboard')]
      ),
    ]) {
      testWidgets(name, (tester) async {
        expectCarton(
            await pageText(tester, product(parts, categories: categories)));
      });
    }
  });

  group('AC-3: milk, coconut milk and cappuccino by size', () {
    const coconut = [
      'en:plant-based-foods-and-beverages',
      'en:plant-based-foods',
      'en:fruit-based-foods-and-beverages',
      'en:fruit-based-foods',
      'en:fruits-and-vegetables-based-foods',
      'en:coconuts-and-their-products',
      'en:coconut-milks-and-creams',
    ];
    const cappuccino = [
      'en:dairies',
      ...drink,
      'en:dairy-drinks',
      'en:coffee-drinks',
      'en:cappuccino',
    ];
    const buttermilk = [
      'en:dairies',
      'en:fermented-foods',
      'en:fermented-milk-products',
      'en:soured-milks',
      'en:buttermilks',
    ];
    const kefir = [
      'en:dairies',
      ...drink,
      'en:dairy-drinks',
      'en:fermented-foods',
      'en:fermented-milk-products',
      'en:fermented-milk-drinks',
      'en:soured-milks',
      'en:kefir',
    ];
    const milkOnly = ['en:dairies', 'en:milks'];
    const milkPowderWithMilks = [...milkPowder, 'en:milks'];

    for (final (name, categories, quantity) in [
      ('buttermilk, child name only', ['en:buttermilks'], null),
      ('kefir, child name only', ['en:kefir'], null),
      ('buttermilk 500 g', buttermilk, '500 g'),
      ('kefir 500 g', kefir, '500 g'),
      ('milk 1 kg', milkOnly, '1 kg'),
      ('coconut milk 400 ml', coconut, '400 ml'),
      ('coconut milk without a size', coconut, null),
      ('cappuccino 250 ml', cappuccino, '250 ml'),
    ]) {
      testWidgets('$name: carton warning', (tester) async {
        expectCarton(await pageText(
            tester,
            product([part(null, 'en:cardboard')],
                categories: categories, quantity: quantity)));
      });
    }

    for (final (name, categories, quantity) in [
      ('coconut milk 150 g', coconut, '150 g'),
      ('milk powder 500 g', milkPowderWithMilks, '500 g'),
      (
        'dried coffee milk',
        ['en:dairies', 'en:evaporated-milks', 'en:dried-coffee-milks'],
        '500 g'
      ),
      ('cappuccino 200 g', cappuccino, '200 g'),
    ]) {
      testWidgets('$name: tear test', (tester) async {
        final text = await pageText(
            tester,
            product([part(null, 'en:cardboard')],
                categories: categories, quantity: quantity));
        expect(text, contains(tearTitle));
        expect(text, isNot(contains(warning)));
        expect(text, isNot(contains(paper)));
      });
    }
  });

  group('AC-4: outer boxes, and cardboard the page can\'t judge', () {
    for (final (name, parts) in [
      (
        '9010158003014',
        [
          part('en:pot', 'en:pp-5-polypropylene'),
          part('en:packaging', 'en:cardboard'),
          part('de:Siegeldeckel', 'en:aluminium'),
        ]
      ),
      (
        'six bottles in a box',
        [part('en:bottle', 'en:brown-glass'), part('en:box', 'en:cardboard')]
      ),
      (
        'a bottle without a material in a box',
        [part('en:bottle', null), part('en:box', 'en:cardboard')]
      ),
    ]) {
      testWidgets('$name: the cardboard is paper', (tester) async {
        final text = await pageText(tester, product(parts));
        expect(
            text,
            contains(RegExp('${RegExp.escape(paper)}\n'
                '(Paper or cardboard|Box)')));
        expect(text, isNot(contains(cartonText)));
      });
    }

    testWidgets('4099200122670: the page can\'t tell', (tester) async {
      final text = await pageText(tester,
          product([part(null, 'en:plastic'), part(null, 'en:paperboard')]));
      expect(text, contains(warning));
      expect(text, contains('$cartonText $outerBoxText'));
      expect(text, isNot(contains(paper)));
    });

    for (final (name, categories, quantity) in [
      ('soup', ['en:meals', 'en:soups'], null),
      ('sauce', ['en:condiments', 'en:sauces'], null),
      ('tea bags, "20 bags"', teaBags, '20 bags'),
      ('drink capsules', coffeeCapsules, '10 capsules'),
      ('a drink powder', milkPowder, null),
      ('a broth', ['en:broths'], null),
      (
        'dried coffee milk',
        [
          'en:dairies',
          'en:evaporated-milks',
          'en:coffee-milks',
          'en:dried-coffee-milks'
        ],
        null
      ),
      ('dried coffee milk, child name only', ['en:dried-coffee-milks'], null),
      ('another drink sold by weight', instantChicory, '100 g'),
      ('a product without a category', <String>[], '1 l'),
    ]) {
      testWidgets('$name in cardboard: tear test', (tester) async {
        final text = await pageText(
            tester,
            product([part(null, 'en:cardboard')],
                categories: categories, quantity: quantity));
        expect(text, contains(tearTitle));
        expect(text, contains('Put it in the paper bin.'));
        expect(text, contains('Put it in the yellow bin.'));
        expect(text, isNot(contains(paper)));
        expect(text, isNot(contains(yellow)));
        expect(text, isNot(contains(warning)));
      });
    }

    testWidgets('other food in cardboard is paper', (tester) async {
      final text = await pageText(
          tester,
          product([part('en:box', 'en:cardboard')],
              categories: ['en:plant-based-foods-and-beverages', 'en:pastas']));
      expect(text, contains('$paper\nBox'));
      expect(text, isNot(contains(tearTitle)));
    });
  });

  group('AC-5: unknown materials and saved products', () {
    testWidgets('no packaging data: the guide', (tester) async {
      final text = await pageText(tester, product([]));
      expect(text, contains(unknownText));
      expect(text, contains(guideRow));
    });

    testWidgets('Nutella: the guide, and no bin for the jar', (tester) async {
      final text = await pageText(
          tester,
          product([
            part('en:bottle', 'en:plastic', 'en:recycle'),
            part('en:jar', null),
          ], categories: [
            'en:spreads'
          ], tags: [
            'en:jar: clear glass (recycle)'
          ]));
      expect(text, contains('not known for: Jar.'));
      expect(text, contains(guideRow));
      expect(text, isNot(contains(RegExp('Gelber Sack\\)\n.*Jar'))));
    });

    testWidgets('a milk carton saved with only its tags', (tester) async {
      final json = milkCarton.toJson()..remove('packaging_parts');
      final old = Product.fromJson(jsonDecode(jsonEncode(json)));
      expect(old.packagingParts, isEmpty);
      expectCarton(await pageText(tester, old));
    });

    testWidgets('saved tags that repeat one carton', (tester) async {
      // The tags of 90087493.
      expectCarton(await pageText(tester,
          product([], tags: ['en:tetra-pak', 'en:brick', 'en:cardboard'])));
    });

    test('the parts are requested, and survive saving', () {
      expect(Product.openFoodFactsFields, contains('packagings'));
      final saved = ScanRecord(
          product: product([part('en:bottle', 'en:glass', 'en:reuse')]),
          scannedAt: DateTime(2026));
      final back = ScanRecord.fromJson(jsonDecode(jsonEncode(saved.toJson())));
      final kept = back.product.packagingParts.single;
      expect((kept.shape, kept.material, kept.recycling),
          ('en:bottle', 'en:glass', 'en:reuse'));
    });

    test('parts in API v2 form are read, and other values left out', () {
      final p = Product.fromOpenFoodFacts({
        'product_name': 'X',
        'packagings': [
          {'shape': 'en:bottle', 'material': ''},
          'not a part',
        ],
      }, barcode: '1')!;
      expect(p.packagingParts.single.shape, 'en:bottle');
      expect(p.packagingParts.single.material, isNull);
      final none = Product.fromOpenFoodFacts(
          {'product_name': 'X', 'packagings': 'none'},
          barcode: '1')!;
      expect(none.packagingParts, isEmpty);
    });
  });

  group('AC-6: the sorting guide', () {
    for (final (name, screen) in [
      ('a product page', page(milkCarton)),
      ('Settings', const ProfileScreen()),
    ]) {
      testWidgets('opens from $name', (tester) async {
        await open(tester, screen);
        await tester.tap(find.text(guideLink));
        await tester.pumpAndSettle();
        expect(find.text('Sorting guide for Austria'), findsOneWidget);
        final text = tester
            .widgetList<Text>(find.descendant(
                of: find.byType(BottomSheet), matching: find.byType(Text)))
            .map((t) => t.data)
            .join('\n');
        for (final words in [
          '$yellow\nPlastic and metal packaging',
          '$paper\nPaper and cardboard',
          '$guideRow\nClear glass',
          '$coloured\nColoured glass',
          warning,
          'Milk and juice cartons, coffee cups, and coated frozen-food boxes',
          'Packaging that tears easily is paper',
        ]) {
          expect(text, contains(words));
        }
        await tester.tap(find.text('Got it'));
        await tester.pumpAndSettle();
        expect(find.byType(BottomSheet), findsNothing);
      });
    }

    testWidgets('nothing in the other countries', (tester) async {
      for (final country in Country.all) {
        final here = country == Country.austria ? findsOneWidget : findsNothing;
        await open(tester, page(milkCarton), country: country);
        expect(find.text('Which bin in Austria:'), here, reason: country.name);
        expect(find.text(guideLink), here, reason: country.name);
        await tester.pumpWidget(const SizedBox());
        await open(tester, const ProfileScreen(), country: country);
        expect(find.text(guideLink), here, reason: country.name);
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  for (final (name, size, scale) in [
    ('smallest iPhone', const Size(320, 6000), 1.0),
    ('large text', const Size(393, 9000), 2.0),
  ]) {
    testWidgets('fits and is accessible: $name', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final handle = tester.ensureSemantics();
      Future<void> check() async {
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
      }

      // The warning, every kind of row, the deposit note, and the guide.
      await open(
          tester,
          page(product([
            part('en:bottle', 'en:plastic'),
            part('en:brick', 'en:tetra-pak'),
            part('en:box', 'en:cardboard'),
            part('en:jar', null),
          ])),
          size: size);
      await check();
      await open(tester,
          page(product([part(null, 'en:cardboard')], categories: ['en:soups'])),
          size: size);
      expect(find.text(tearTitle), findsOneWidget);
      await check();
      await tester.tap(find.text(guideLink));
      await tester.pumpAndSettle();
      await check();
      await tester.pumpWidget(const SizedBox());
      await open(tester, const ProfileScreen(), size: size);
      await check();
      handle.dispose();
    });
  }

  test('AC-7: the privacy policy names the sorting rules', () {
    final html = File('web/privacy.html').readAsStringSync();
    String between(String from, String to) =>
        html.substring(html.indexOf(from), html.indexOf(to));
    expect(between('<h2>3.', '<h2>4.'), contains('sorting rules'));
    expect(between('<h2>5.', '<h2>6.'), contains('sorting rules'));
    final history = RegExp(r'<li>([^:<]+): ([^<]+)</li>')
        .allMatches(html.substring(html.indexOf('Version history')))
        .toList();
    expect(history.map((entry) => entry[2]),
        anyElement(contains('sorting rules')));
    // The date at the top is the date of the newest change.
    expect(html, contains('Last updated: ${history.first[1]}<'));
  });
}
