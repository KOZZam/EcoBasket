import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/country.dart';
import '../services/basket_store.dart';
import '../services/find_country.dart';
import '../services/links.dart';
import '../theme/app_theme.dart';
import '../widgets/basket_counter.dart';

/// Settings, support and data (Figma 10, without the account parts: D1).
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
            style: TextButton.styleFrom(foregroundColor: AppColors.orange),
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
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(28, 8, 20, 130),
          children: [
            const Row(
              children: [
                Expanded(child: Text('Settings', style: AppText.title)),
                BasketCounter(),
              ],
            ),
            const SizedBox(height: 28),
            const Text('Support', style: AppText.section),
            const SizedBox(height: 10),
            const Text(
              'Reach out to us with any issues, requests or suggestions via:',
              style: AppText.label,
            ),
            _Link(
              text: Links.supportEmail,
              onTap: () => openLink(context, Links.supportMail()),
            ),
            _Link(
              text: 'Made by A.',
              onTap: () => openLink(context, Links.creator),
            ),
            const SizedBox(height: 28),
            const Text('About the score', style: AppText.section),
            const SizedBox(height: 10),
            const Text(
              'The Green-Score grades a product\'s environmental impact from '
              'A+ to F. Open Food Facts calculates it. Some products, such as '
              'water, are not rated.',
              style: AppText.label,
            ),
            _Link(
              text: 'How the Green-Score works',
              onTap: () => openLink(context, Links.greenScoreInfo),
            ),
            _Link(
              text: 'Product data: Open Food Facts (ODbL)',
              onTap: () => openLink(context, Links.openFoodFacts),
            ),
            const SizedBox(height: 28),
            const Text('Better choices', style: AppText.section),
            const SizedBox(height: 10),
            const Text(
              'Product pages suggest similar products with a better '
              'Green-Score, sold in:',
              style: AppText.label,
            ),
            const SizedBox(height: 8),
            const _CountryPicker(),
            _Link(
              text: 'Use my location',
              onTap: () => useMyLocation(context),
            ),
            const SizedBox(height: 28),
            const Text('Your data', style: AppText.section),
            const SizedBox(height: 10),
            const Text(
              'There is no account. Your basket, carts and scan history stay '
              'on this phone. Scanned barcodes are sent to Open Food Facts to '
              'look up the product.',
              style: AppText.label,
            ),
            const SizedBox(height: 20),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton(
                style: FilledButton.styleFrom(
                    backgroundColor: AppColors.orange,
                    minimumSize: const Size(190, 48)),
                onPressed: () => _clearData(context),
                child: const Text('Clear my data'),
              ),
            ),
            const SizedBox(height: 28),
            const Text('Legal', style: AppText.section),
            const SizedBox(height: 4),
            _Link(
              text: 'Privacy policy',
              onTap: () =>
                  openLink(context, Links.privacyPolicy(), sameTab: true),
            ),
            _Link(
              text: 'Impressum',
              onTap: () => openLink(context, Links.impressum(), sameTab: true),
            ),
          ],
        ),
      ),
    );
  }
}

class _Link extends StatelessWidget {
  const _Link({required this.text, required this.onTap});

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      link: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            text,
            style: AppText.label.copyWith(
              fontWeight: FontWeight.w600,
              decoration: TextDecoration.underline,
              decorationColor: AppColors.lime,
              decorationThickness: 2,
            ),
          ),
        ),
      ),
    );
  }
}

class _CountryPicker extends StatelessWidget {
  const _CountryPicker();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<BasketStore>();
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.navy),
          borderRadius: BorderRadius.circular(12),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: store.country.code,
            style: AppText.label,
            borderRadius: BorderRadius.circular(12),
            menuMaxHeight: 360,
            items: [
              for (final country in Country.all)
                DropdownMenuItem(
                    value: country.code, child: Text(country.name)),
            ],
            onChanged: (code) {
              final country = Country.byCode(code);
              if (country != null) store.setCountry(country);
            },
          ),
        ),
      ),
    );
  }
}
