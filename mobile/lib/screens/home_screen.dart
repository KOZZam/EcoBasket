import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/basket.dart';
import '../services/basket_store.dart';
import 'cart_screen.dart';
import 'history_screen.dart';
import 'my_carts_screen.dart';
import 'profile_screen.dart';
import 'scanner_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;

  static const _screens = [HomeTab(), CartScreen(), ProfileScreen()];

  @override
  Widget build(BuildContext context) {
    final basketCount = context.watch<BasketStore>().basketCount;
    return Scaffold(
      body: IndexedStack(index: _selectedIndex, children: _screens),
      // Task 3.2 replaces this with the flat Figma bar, Search included (D7).
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (index) => setState(() => _selectedIndex = index),
        selectedItemColor: const Color(0xFF4CAF50),
        unselectedItemColor: Colors.grey,
        items: [
          const BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Home'),
          BottomNavigationBarItem(
            icon: Badge(
              isLabelVisible: basketCount > 0,
              label: Text('$basketCount'),
              child: const Icon(Icons.shopping_basket),
            ),
            label: 'Basket',
          ),
          const BottomNavigationBarItem(
              icon: Icon(Icons.settings), label: 'Settings'),
        ],
      ),
      floatingActionButton: _selectedIndex == 0
          ? FloatingActionButton.extended(
              onPressed: () => openScanner(context),
              backgroundColor: const Color(0xFF4CAF50),
              foregroundColor: Colors.white,
              icon: const Icon(Icons.qr_code_scanner),
              label: const Text('Scan product'),
            )
          : null,
    );
  }
}

void openScanner(BuildContext context) => Navigator.push(
    context, MaterialPageRoute(builder: (_) => const ScannerScreen()));

class HomeTab extends StatelessWidget {
  const HomeTab({super.key});

  @override
  Widget build(BuildContext context) {
    final stats = context.watch<BasketStore>().choiceStats();

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          const Text(
            'Your foodprint',
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            'Share of products rated A or B in the baskets you saved',
            style: TextStyle(fontSize: 15, color: Colors.grey[700]),
          ),
          const SizedBox(height: 16),
          if (stats.allTime.rated == 0)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(20.0),
                child: Text(
                  'Scan products, add them to your basket and save it after '
                  'shopping. Your share of good choices appears here.',
                  style: TextStyle(fontSize: 16),
                ),
              ),
            )
          else
            Row(
              children: [
                Expanded(child: _ShareCard('This month', stats.thisMonth)),
                const SizedBox(width: 8),
                Expanded(child: _ShareCard('This year', stats.thisYear)),
                const SizedBox(width: 8),
                Expanded(child: _ShareCard('Since start', stats.allTime)),
              ],
            ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: _ActionCard(
                  icon: Icons.history,
                  title: 'Scan history',
                  onTap: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const HistoryScreen())),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _ActionCard(
                  icon: Icons.receipt_long,
                  title: 'My carts',
                  onTap: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const MyCartsScreen())),
                ),
              ),
            ],
          ),
          const SizedBox(height: 80),
        ],
      ),
    );
  }
}

class _ShareCard extends StatelessWidget {
  const _ShareCard(this.title, this.summary);

  final String title;
  final BasketSummary summary;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        child: Column(
          children: [
            Text(
              summary.goodSharePercent ?? '–',
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0C1739),
              ),
            ),
            const SizedBox(height: 4),
            Text(title, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  const _ActionCard(
      {required this.icon, required this.title, required this.onTap});

  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              Icon(icon, size: 36, color: const Color(0xFF0C1739)),
              const SizedBox(height: 8),
              Text(title,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                  textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }
}
