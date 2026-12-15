import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/basket_store.dart';
import '../services/links.dart';

/// Settings, support and data (Figma 10, without the account parts: D1).
/// Task 3.9 restyles it and adds the privacy policy link (5.7).
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _clearData(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear my data?'),
        content: const Text(
          'This removes your basket, saved carts and scan history from this '
          'phone. It can\'t be undone.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await context.read<BasketStore>().clearAll();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Your data was removed from this phone.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const _SectionTitle('Help & support'),
          Card(
            child: ListTile(
              leading: const Icon(Icons.mail_outline),
              title: const Text('Contact us'),
              subtitle: const Text(Links.supportEmail),
              onTap: () => openLink(context, Links.supportMail()),
            ),
          ),
          const _SectionTitle('About the score'),
          Card(
            child: Column(
              children: [
                const ListTile(
                  leading: Icon(Icons.eco_outlined),
                  title: Text('Green-Score'),
                  subtitle: Text(
                    'Grades from A+ to F for a product\'s environmental '
                    'impact, calculated by Open Food Facts. Some products, '
                    'such as water, are not rated.',
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.open_in_new),
                  title: const Text('How the Green-Score works'),
                  onTap: () => openLink(context, Links.greenScoreInfo),
                ),
                ListTile(
                  leading: const Icon(Icons.storage_outlined),
                  title: const Text('Product data: Open Food Facts'),
                  subtitle: const Text(
                      'Available under the Open Database License (ODbL).'),
                  onTap: () => openLink(context, Links.openFoodFacts),
                ),
              ],
            ),
          ),
          const _SectionTitle('Your data'),
          Card(
            child: Column(
              children: [
                const ListTile(
                  leading: Icon(Icons.phone_iphone),
                  title: Text('Everything stays on this phone'),
                  subtitle: Text(
                    'There is no account. Scanned barcodes are sent to Open '
                    'Food Facts to look up the product.',
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.delete_outline, color: Colors.red),
                  title: const Text('Clear my data',
                      style: TextStyle(color: Colors.red)),
                  onTap: () => _clearData(context),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
        child: Text(text,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      );
}
