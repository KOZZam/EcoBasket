import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/country.dart';
import '../models/product.dart';
import '../services/basket_store.dart';
import '../services/open_food_facts_service.dart';
import '../services/word_suggestions.dart';
import '../services/visit_counter.dart';
import '../theme/app_theme.dart';
import '../widgets/basket_counter.dart';
import '../widgets/empty_state.dart';
import '../widgets/product_tile.dart';
import 'scanner_screen.dart';

/// Search by name (Figma 4.2, plans 3.8 and W.10). Completes words from a list
/// in the app, and shows products once the person pauses typing. Open Food
/// Facts allows 10 searches a minute, so not on every letter.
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

  /// How long typing has to pause before the app looks for products.
  static const _pause = Duration(milliseconds: 500);

  List<String> _words = const [];
  List<SearchHit>? _hits;
  String? _error;
  bool _searching = false;

  /// True when products only come after pressing search.
  bool _pressSearch = false;
  String? _opening;

  Timer? _timer;
  String _typed = '';

  /// Counts up with every change, so a late answer to older words is dropped.
  int _turn = 0;

  Country get _country => context.read<BasketStore>().country;

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    if (widget.service == null) _service.close();
    super.dispose();
  }

  void _onTyping(String value) {
    final text = value.trim();
    if (text == _typed) return;
    _typed = text;
    _timer?.cancel();
    _turn++;
    setState(() {
      _searching = false;
      _pressSearch = false;
      _error = null;
      _words = suggestWords(text, _country);
      if (text.isEmpty) _hits = null;
    });
    // A barcode is only worth looking up when it is complete.
    if (text.length >= 3 && !RegExp(r'^\d+$').hasMatch(text)) {
      _timer = Timer(_pause, () => _searchWhileTyping(text));
    }
  }

  /// Counts the first search after Search opens, not every letter typed.
  bool _searchCounted = false;

  void _countSearch() {
    if (_searchCounted) return;
    _searchCounted = true;
    VisitCounter.count(VisitEvent.search);
  }

  Future<void> _searchWhileTyping(String text) async {
    final turn = _turn;
    _countSearch();
    List<SearchHit>? hits;
    try {
      hits = await _service.searchWhileTyping(text, country: _country);
    } on LookupException {
      // Nobody asked for this search, so it fails quietly.
    }
    if (!mounted || turn != _turn) return;
    setState(() {
      _hits = hits;
      _pressSearch = hits == null;
    });
  }

  Future<void> _search() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    FocusScope.of(context).unfocus();
    _timer?.cancel();
    _typed = text;
    final turn = ++_turn;
    _countSearch();
    setState(() {
      _searching = true;
      _pressSearch = false;
      _error = null;
      _words = const [];
    });
    List<SearchHit>? hits;
    String? error;
    try {
      hits = await _service.search(text, country: _country);
    } catch (e) {
      error = searchErrorMessage(e);
    }
    if (!mounted || turn != _turn) return;
    setState(() {
      _searching = false;
      _hits = hits;
      _error = error;
    });
  }

  void _pickWord(String word) {
    _controller.text = word;
    _search();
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
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
          children: [
            const Align(
                alignment: Alignment.centerRight, child: BasketCounter()),
            const SizedBox(height: 24),
            _SearchBox(
                controller: _controller,
                searching: _searching,
                words: _words,
                onTyping: _onTyping,
                onPickWord: _pickWord,
                onSearch: _search),
            const SizedBox(height: 24),
            if (_error != null)
              EmptyState(title: 'Hmm', message: _error!)
            else if (_pressSearch)
              const Text('Press search to see products.',
                  textAlign: TextAlign.center, style: AppText.label)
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
      required this.words,
      required this.onTyping,
      required this.onPickWord,
      required this.onSearch});

  final TextEditingController controller;
  final bool searching;

  /// Words that complete what was typed.
  final List<String> words;
  final ValueChanged<String> onTyping;
  final ValueChanged<String> onPickWord;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.white,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: AppColors.orangeSoft, width: 3),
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
                    autocorrect: false,
                    onChanged: onTyping,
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
          for (final word in words)
            InkWell(
              onTap: () => onPickWord(word),
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: AppColors.card))),
                child: Row(
                  children: [
                    Expanded(
                        child: Text(word,
                            style: AppText.label.copyWith(fontSize: 16))),
                    const Icon(Icons.north_west,
                        size: 18, color: AppColors.orange),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
