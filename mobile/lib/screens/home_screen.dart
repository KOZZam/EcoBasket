import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/basket.dart';
import '../services/basket_store.dart';
import '../theme/app_theme.dart';
import '../widgets/app_nav_bar.dart';
import '../widgets/basket_counter.dart';
import '../widgets/clouds.dart';
import 'history_screen.dart';
import 'my_carts_screen.dart';
import 'profile_screen.dart';
import 'scanner_screen.dart';
import 'search_screen.dart';

/// The app shell: four places plus the scanner, reached from the flat bar.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  NavTab _tab = NavTab.home;

  static const _pages = {
    NavTab.carts: MyCartsScreen(),
    NavTab.search: SearchScreen(),
    NavTab.home: HomeTab(),
    NavTab.settings: ProfileScreen(),
  };

  void _select(NavTab tab) {
    if (tab == NavTab.scan) {
      openScanner(context);
    } else {
      setState(() => _tab = tab);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = _pages.keys.toList();
    return Scaffold(
      extendBody: true,
      body: IndexedStack(
        index: pages.indexOf(_tab),
        children: _pages.values.toList(),
      ),
      bottomNavigationBar: AppNavBar(current: _tab, onTap: _select),
    );
  }
}

void openScanner(BuildContext context) => openScannerRoute(context);

/// Home (Figma 3, "Your foodprint"). The clouds show the share of products
/// rated A+, A or B in saved baskets, instead of kg CO₂e (decision D5).
class HomeTab extends StatelessWidget {
  const HomeTab({super.key});

  @override
  Widget build(BuildContext context) {
    final stats = context.watch<BasketStore>().choiceStats();
    final empty = stats.allTime.rated == 0;

    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.skyTop, AppColors.sky, AppColors.sky],
          stops: [0, 0.18, 1],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
          children: [
            const Align(
                alignment: Alignment.centerRight, child: BasketCounter()),
            const SizedBox(height: 8),
            const Text('Your foodprint',
                style: AppText.title, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            Text(
              empty
                  ? 'Scan products, add them to your basket and save it after '
                      'shopping. Here you\'ll see how many of them were good '
                      'choices.'
                  : 'Good choices (rated A or B) in the baskets you saved:',
              style: AppText.label,
            ),
            const SizedBox(height: 12),
            _CloudFigure(
              summary: stats.allTime,
              caption: 'Since you started',
              color: AppColors.cloudDark,
              big: true,
              alignment: Alignment.centerRight,
            ),
            _CloudFigure(
              summary: stats.thisYear,
              caption: 'This year',
              color: AppColors.cloudMid,
              alignment: Alignment.centerLeft,
            ),
            _CloudFigure(
              summary: stats.thisMonth,
              caption: 'This month',
              color: AppColors.white,
              alignment: Alignment.centerRight,
            ),
            const SizedBox(height: 8),
            Center(
              child: TextButton(
                onPressed: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const HistoryScreen())),
                child: Text('Scan history',
                    style: AppText.label.copyWith(
                        color: AppColors.muted,
                        decoration: TextDecoration.underline)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CloudFigure extends StatelessWidget {
  const _CloudFigure({
    required this.summary,
    required this.caption,
    required this.color,
    required this.alignment,
    this.big = false,
  });

  final BasketSummary summary;
  final String caption;
  final Color color;
  final Alignment alignment;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final value = summary.goodSharePercent ?? '–';
    return Align(
      alignment: alignment,
      child: FractionallySizedBox(
        widthFactor: big ? 0.95 : 0.8,
        child: AspectRatio(
          aspectRatio: big ? 1.9 : 2.3,
          child: Semantics(
            label: '$caption: $value good choices',
            excludeSemantics: true,
            child: Cloud(
              color: color,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 28, 20, 8),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    FittedBox(
                      child: Text(value,
                          style: TextStyle(
                              fontFamily: AppText.body,
                              fontWeight: FontWeight.w700,
                              fontSize: big ? 44 : 34,
                              color: AppColors.navy)),
                    ),
                    Text(caption, style: AppText.label),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
