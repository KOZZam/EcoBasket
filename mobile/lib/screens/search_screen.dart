import 'package:flutter/material.dart';

import '../models/product.dart';
import '../services/open_food_facts_service.dart';
import '../theme/app_theme.dart';
import '../widgets/basket_counter.dart';
import '../widgets/empty_state.dart';
import '../widgets/product_tile.dart';
import 'scanner_screen.dart';

/// Search by name (Figma 4.2, plan 3.8). Searches when the person presses
/// search on the keyboard, not on every letter: Open Food Facts allows 10
/// searches a minute.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, this.service});

  /// For tests; the screen makes its own otherwise.
  final OpenFoodFactsService? service;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late final OpenFoodFactsService _service =
      widget.service ?? OpenFoodFactsService();
  final _controller = TextEditingController();

  List<SearchHit>? _hits;
  String? _error;
  bool _searching = false;
  String? _opening;

  @override
  void dispose() {
    _controller.dispose();
    if (widget.service == null) _service.close();
    super.dispose();
  }

  Future<void> _search() async {
    final query = _controller.text.trim();
    if (query.isEmpty || _searching) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _searching = true;
      _error = null;
    });
    try {
      final hits = await _service.search(query);
      if (mounted) setState(() => _hits = hits);
    } catch (e) {
      if (mounted) setState(() => _error = searchErrorMessage(e));
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _open(SearchHit hit) async {
    if (_opening != null) return;
    setState(() => _opening = hit.barcode);
    await openProduct(context, _service, hit.barcode);
    if (mounted) setState(() => _opening = null);
  }

  @override
  Widget build(BuildContext context) {
    final hits = _hits;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
          children: [
            const Align(
                alignment: Alignment.centerRight, child: BasketCounter()),
            const SizedBox(height: 24),
            _SearchBox(
                controller: _controller,
                searching: _searching,
                onSearch: _search),
            const SizedBox(height: 24),
            if (_error != null)
              EmptyState(title: 'Hmm', message: _error!)
            else if (hits != null && hits.isEmpty)
              const EmptyState(
                title: 'Nothing found',
                message: 'Try another word, or the name in German.',
              )
            else if (hits != null)
              for (final hit in hits)
                ProductTile(
                  product: Product(
                    barcode: hit.barcode,
                    name: hit.name,
                    brand: hit.brand,
                    imageUrl: hit.imageUrl,
                  ),
                  subtitle: hit.brand,
                  showScore: false,
                  outlined: true,
                  trailing: _opening == hit.barcode
                      ? const Padding(
                          padding: EdgeInsets.all(14),
                          child: SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2)),
                        )
                      : null,
                  onTap: () => _open(hit),
                ),
          ],
        ),
      ),
    );
  }
}

String searchErrorMessage(Object error) => switch (error) {
      TooManyRequests() =>
        'Too many searches in a short time. Wait a minute and try again.',
      NoConnection() =>
        'No internet connection. Check your connection and try again.',
      _ => 'Search isn\'t working right now. Please try again later.',
    };

/// The orange "What are we looking for?" box.
class _SearchBox extends StatelessWidget {
  const _SearchBox(
      {required this.controller,
      required this.searching,
      required this.onSearch});

  final TextEditingController controller;
  final bool searching;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        border: Border.all(color: AppColors.orangeSoft, width: 3),
        borderRadius: BorderRadius.circular(18),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: AppColors.orange,
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
            child: const FittedBox(
              child: Text('What are we looking for?',
                  style: TextStyle(
                      fontFamily: AppText.heading,
                      fontSize: 28,
                      color: AppColors.white)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: controller,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => onSearch(),
                    style: AppText.label.copyWith(fontSize: 18),
                    decoration: const InputDecoration(
                      hintText: 'Potatoes, oat drink…',
                      border: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                  ),
                ),
                searching
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2)),
                      )
                    : IconButton(
                        tooltip: 'Search',
                        icon: const Icon(Icons.search,
                            color: AppColors.orange, size: 28),
                        onPressed: onSearch,
                      ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
