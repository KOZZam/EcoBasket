import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/country.dart';
import '../models/green_score.dart';
import '../models/product.dart';
import '../models/product_facts.dart';
import '../services/basket_store.dart';
import '../services/find_country.dart';
import '../services/links.dart';
import '../services/open_food_facts_service.dart';
import '../services/visit_counter.dart';
import '../theme/app_theme.dart';
import '../widgets/basket_counter.dart';
import '../widgets/green_score_badge.dart';
import '../widgets/product_image.dart';
import '../widgets/product_tile.dart';
import '../widgets/sorting_guide.dart';
import 'added_to_basket_screen.dart';
import 'scanner_screen.dart';

/// Product overview (Figma 5). The score badge and its "?" replace the
/// g CO₂e value; Benefits and Concerns come from Open Food Facts facts. The
/// footprint table and "near you" alternatives are left out: there is no
/// honest data for them (plan 3.4).
class ProductDetailScreen extends StatelessWidget {
  const ProductDetailScreen({super.key, required this.product, this.service});

  final Product product;

  /// For tests; the app shares one service so suggestions are cached.
  final OpenFoodFactsService? service;

  Future<void> _addToBasket(BuildContext context) async {
    VisitCounter.count(VisitEvent.addToBasket);
    await context.read<BasketStore>().add(product);
    if (!context.mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => AddedToBasketScreen(product: product)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final facts = ProductFacts.of(product);
    // Open Food Facts lists every brand name ("Edeka, Edeka Bio, …");
    // the title uses the first, the details list them all.
    final brand = product.brand?.split(',').first.trim();
    final title = brand == null || brand.isEmpty
        ? product.name
        : '${product.name} by $brand';
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 12, 0),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Close',
                    icon: const Icon(Icons.close,
                        color: AppColors.orange, size: 30),
                    onPressed: () => Navigator.pop(context),
                  ),
                  const Spacer(),
                  const BasketCounter(),
                ],
              ),
            ),
            const Text('Here\'s what I found',
                style: AppText.section, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(title,
                  textAlign: TextAlign.center,
                  style: AppText.label.copyWith(fontSize: 20)),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 220,
              child: ProductImage(product, fit: BoxFit.contain, iconSize: 80),
            ),
            const SizedBox(height: 16),
            _ScoreRow(product.greenScore),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: FilledButton(
                onPressed: () => _addToBasket(context),
                child: const Text('Add to basket'),
              ),
            ),
            _BetterChoices(product, service ?? sharedService),
            const SizedBox(height: 28),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('About this product:', style: AppText.section),
                  const SizedBox(height: 8),
                  if (product.brand != null) _InfoRow('Brand', product.brand!),
                  if (product.quantity != null)
                    _InfoRow('Quantity', product.quantity!),
                  if (_category(product) case final category?)
                    _InfoRow('Category', category),
                  if (product.origins != null)
                    _InfoRow('Origin', product.origins!),
                  if (product.ingredients != null)
                    _InfoRow('Ingredients', product.ingredients!),
                  if (product.allergens.isNotEmpty)
                    _InfoRow('Allergens', _readable(product.allergens)),
                  if (product.novaGroup != null)
                    _InfoRow('Processing', _nova(product.novaGroup!)),
                  if (product.nutriScore != null)
                    _InfoRow('Nutri-Score', product.nutriScore!.toUpperCase()),
                  if (product.packaging.isNotEmpty)
                    _InfoRow('Packaging', _readable(product.packaging)),
                  _InfoRow('Barcode', product.barcode),
                  if (product.nutrition.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    const Text('Nutrition per 100 g or ml:',
                        style: AppText.section),
                    const SizedBox(height: 8),
                    for (final MapEntry(:key, :value)
                        in Product.nutrientNames.entries)
                      if (product.nutrition[key] case final amount?)
                        _InfoRow(value.trim(), _amount(key, amount),
                            indent: value.startsWith(' ')),
                  ],
                ],
              ),
            ),
            DisposalSection(product),
            if (facts.benefits.isNotEmpty || facts.concerns.isNotEmpty) ...[
              const SizedBox(height: 20),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (facts.benefits.isNotEmpty)
                      Expanded(
                        child: _FactBox(
                          title: 'Benefits:',
                          items: facts.benefits,
                          color: AppColors.lime,
                          textColor: AppColors.navy,
                        ),
                      ),
                    if (facts.concerns.isNotEmpty)
                      Expanded(
                        child: _FactBox(
                          title: 'Concerns:',
                          items: facts.concerns,
                          color: AppColors.orange,
                          textColor: AppColors.white,
                        ),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            OpenFoodFactsCredit(barcode: product.barcode),
          ],
        ),
      ),
    );
  }
}

class _ScoreRow extends StatelessWidget {
  const _ScoreRow(this.score);

  final GreenScore score;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            tooltip: 'What is the Green-Score?',
            icon: const Icon(Icons.help_outline, color: AppColors.lime),
            onPressed: () => openLink(context, Links.greenScoreInfo),
          ),
          GreenScoreBadge(score, size: 48),
          const SizedBox(width: 12),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  score.isRated
                      ? 'Green-Score ${score.label}'
                      : 'Not rated yet',
                  style: AppText.label.copyWith(fontSize: 18),
                ),
                if (score.isRated) ...[
                  const SizedBox(height: 4),
                  ScoreVerdictPill(score),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FactBox extends StatelessWidget {
  const _FactBox({
    required this.title,
    required this.items,
    required this.color,
    required this.textColor,
  });

  final String title;
  final List<String> items;
  final Color color;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 3),
      padding: const EdgeInsets.all(16),
      decoration:
          BoxDecoration(color: color, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: AppText.label.copyWith(fontSize: 22, color: textColor)),
          const SizedBox(height: 6),
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text('• $item',
                  style: AppText.label.copyWith(color: textColor)),
            ),
        ],
      ),
    );
  }
}

/// Attribution required by the Open Food Facts licence (plan 1.6).
class OpenFoodFactsCredit extends StatelessWidget {
  const OpenFoodFactsCredit({super.key, required this.barcode});

  final String barcode;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: TextButton.icon(
        onPressed: () => openLink(context, Links.product(barcode)),
        icon: const Icon(Icons.open_in_new, size: 16),
        label: const Text('Data from Open Food Facts (ODbL)'),
      ),
    );
  }
}

/// One service for all product pages, so suggestions already loaded for a
/// category are not asked for again (the search allows 10 a minute).
final sharedService = OpenFoodFactsService();

/// "Better choices in Austria": products of the same category, sold in the
/// person's country, with a better Green-Score. Hidden for A+ products, and
/// when there is nothing to show or the search fails.
class _BetterChoices extends StatefulWidget {
  const _BetterChoices(this.product, this.service);

  final Product product;
  final OpenFoodFactsService service;

  @override
  State<_BetterChoices> createState() => _BetterChoicesState();
}

class _BetterChoicesState extends State<_BetterChoices> {
  Future<List<SearchHit>>? _choices;
  Country? _country;
  String? _opening;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final country = context.watch<BasketStore>().country;
    if (country.code != _country?.code) {
      _country = country;
      _choices = widget.service
          .betterChoices(widget.product, country)
          .catchError((Object _) => const <SearchHit>[]);
    }
  }

  Future<void> _open(SearchHit hit) async {
    setState(() => _opening = hit.barcode);
    await openProduct(context, widget.service, hit.barcode);
    if (mounted) setState(() => _opening = null);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<SearchHit>>(
      future: _choices,
      builder: (context, snapshot) {
        final hits = snapshot.data;
        if (hits == null || hits.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Better choices in ${_country!.name}:',
                  style: AppText.section),
              const SizedBox(height: 4),
              Text(
                widget.product.greenScore.isRated
                    ? 'Similar products with a better Green-Score.'
                    : 'Similar products rated A+, A or B.',
                style: AppText.small.copyWith(color: AppColors.muted),
              ),
              // The country is only a guess from the time zone until the
              // person confirms it.
              if (!context.watch<BasketStore>().countryChosen)
                Semantics(
                  link: true,
                  child: InkWell(
                    onTap: () => useMyLocation(context),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        'Not in ${_country!.name}? Use my location',
                        style: AppText.small.copyWith(
                          fontWeight: FontWeight.w600,
                          decoration: TextDecoration.underline,
                          decorationColor: AppColors.lime,
                          decorationThickness: 2,
                        ),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              for (final hit in hits)
                ProductTile(
                  product: Product(
                    barcode: hit.barcode,
                    name: hit.name,
                    brand: hit.brand,
                    imageUrl: hit.imageUrl,
                    greenScore: hit.score,
                  ),
                  subtitle: hit.brand,
                  outlined: true,
                  onTap: _opening == null ? () => _open(hit) : null,
                  trailing: _opening == hit.barcode
                      ? const Padding(
                          padding: EdgeInsets.all(14),
                          child: SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2)),
                        )
                      : null,
                ),
            ],
          ),
        );
      },
    );
  }
}

/// The most specific English category, such as "Hazelnut spreads".
String? _category(Product product) {
  final english = product.categories.where((t) => t.startsWith('en:'));
  return english.isEmpty ? null : ProductFacts.readableTag(english.last);
}

/// English tags made readable and joined: "Milk, Nuts, Soybeans".
String _readable(List<String> tags) {
  final words = <String>[];
  for (final tag in tags) {
    if (!tag.startsWith('en:')) continue;
    final text = ProductFacts.readableTag(tag);
    if (text.isNotEmpty && !words.contains(text)) words.add(text);
  }
  return words.isEmpty
      ? tags.map(ProductFacts.readableTag).toSet().join(', ')
      : words.join(', ');
}

/// The four NOVA groups, as Open Food Facts names them.
String _nova(int group) => switch (group) {
      1 => 'Unprocessed or minimally processed (NOVA 1)',
      2 => 'Processed culinary ingredient (NOVA 2)',
      3 => 'Processed food (NOVA 3)',
      _ => 'Ultra-processed food (NOVA 4)',
    };

String _amount(String nutrient, double amount) {
  if (nutrient == 'energy-kcal') return '${amount.round()} kcal';
  final digits = amount < 1 && amount > 0 ? 2 : 1;
  final text =
      amount.toStringAsFixed(digits).replaceFirst(RegExp(r'\.?0+$'), '');
  return '$text g';
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.label, this.value, {this.indent = false});

  final String label;
  final String value;

  /// For the "of which" lines of the nutrition table.
  final bool indent;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
              width: 120,
              child: Padding(
                padding: EdgeInsets.only(left: indent ? 12 : 0),
                child: Text(label,
                    style: AppText.label.copyWith(
                        fontWeight:
                            indent ? FontWeight.w400 : FontWeight.w600)),
              )),
          Expanded(child: Text(value, style: AppText.label)),
        ],
      ),
    );
  }
}
