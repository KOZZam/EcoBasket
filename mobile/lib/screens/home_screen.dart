import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/basket.dart';
import '../services/account_service.dart';
import '../services/basket_store.dart';
import '../theme/app_theme.dart';
import '../widgets/app_nav_bar.dart';
import '../widgets/basket_counter.dart';
import '../widgets/design_canvas.dart';
import '../widgets/install_hint.dart';
import 'history_screen.dart';
import 'my_carts_screen.dart';
import 'profile_screen.dart';
import 'scanner_screen.dart';
import 'search_screen.dart';
import 'sign_in_screen.dart';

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

    final media = MediaQuery.of(context);
    final width = media.size.width;
    final top = media.padding.top;
    // The night sky of Figma 3 is 393 × 240 points; the title sits where it
    // turns light blue, about 150 points down, scaled to the screen width.
    final titleGap = (width * 150 / 393 - top - 68).clamp(8.0, 200.0);

    return ColoredBox(
      color: AppColors.sky,
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 120),
        child: Stack(
          children: [
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Art('night_sky', fit: BoxFit.fitWidth),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(height: top + 8),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20),
                  child: Align(
                      alignment: Alignment.centerRight, child: BasketCounter()),
                ),
                SizedBox(height: titleGap),
                const Text('Your foodprint',
                    style: AppText.title, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Text(
                    empty
                        ? 'Scan products, add them to your basket and save it '
                            'after shopping. Here you\'ll see how many of them '
                            'were good choices: products with a Green-Score of '
                            'A+, A or B, which have a low impact on the '
                            'environment.'
                        : 'Good choices are products with a Green-Score of A+, '
                            'A or B. Their share in the baskets you saved '
                            '(products that are not rated are left out):',
                    style: AppText.label,
                  ),
                ),
                const SizedBox(height: 8),
                _Clouds(stats),
                const InstallHintCard(),
                const SizedBox(height: 8),
                Center(
                  child: TextButton(
                    onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const HistoryScreen())),
                    child: Text('Scan history',
                        style: AppText.label.copyWith(
                            color: AppColors.muted,
                            decoration: TextDecoration.underline)),
                  ),
                ),
                // The figures are only kept for good with an account.
                if (context.watch<AccountService>() case final account
                    when account.available && !account.signedIn)
                  Center(
                    child: TextButton(
                      onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const SignInScreen())),
                      child: Text('Sign in to keep your figures',
                          style: AppText.label.copyWith(
                              color: AppColors.muted,
                              decoration: TextDecoration.underline)),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The three Figma clouds, each running off a screen edge as in the design,
/// laid out in Figma's 393-point coordinates and scaled to the screen.
class _Clouds extends StatelessWidget {
  const _Clouds(this.stats);

  final ChoiceStats stats;

  @override
  Widget build(BuildContext context) {
    return DesignCanvas(
      width: 393,
      height: 390,
      children: [
        const Positioned(
            left: 0, top: 0, width: 393, height: 231, child: Art('cloud_dark')),
        const Positioned(
            left: 0,
            top: 118,
            width: 281,
            height: 200,
            child: Art('cloud_mid')),
        const Positioned(
            right: 0,
            top: 260,
            width: 253,
            height: 127,
            child: Art('cloud_white')),
        Positioned(
          right: 18,
          top: 92,
          child: _Figure(stats.allTime, 'Since you started',
              big: true, alignEnd: true),
        ),
        Positioned(
          left: 18,
          top: 212,
          child: _Figure(stats.thisYear, 'This year'),
        ),
        Positioned(
          right: 26,
          top: 296,
          child: _Figure(stats.thisMonth, 'This month', alignEnd: true),
        ),
      ],
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure(this.summary, this.caption,
      {this.big = false, this.alignEnd = false});

  final BasketSummary summary;
  final String caption;
  final bool big;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final value = summary.goodSharePercent ?? '–';
    // Inside the scaled canvas, text keeps its design size so it stays in
    // its cloud; the canvas itself grows with the screen.
    return MediaQuery.withNoTextScaling(
      child: Semantics(
        label: '$caption: $value good choices',
        excludeSemantics: true,
        child: Column(
          crossAxisAlignment:
              alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Text(value,
                style: TextStyle(
                    fontFamily: AppText.body,
                    fontWeight: FontWeight.w700,
                    fontSize: big ? 40 : 34,
                    height: 1.1,
                    color: AppColors.navy)),
            Text(caption, style: AppText.label.copyWith(fontSize: 15)),
          ],
        ),
      ),
    );
  }
}
