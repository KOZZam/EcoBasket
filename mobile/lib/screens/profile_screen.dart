import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/country.dart';
import '../models/disposal.dart';
import '../services/account_backend.dart';
import '../services/account_service.dart';
import '../services/basket_store.dart';
import '../services/find_country.dart';
import '../services/links.dart';
import '../services/install_service.dart';
import '../theme/app_theme.dart';
import '../widgets/about_project.dart';
import '../widgets/basket_counter.dart';
import '../widgets/install_hint.dart';
import '../widgets/sorting_guide.dart';
import '../widgets/text_link.dart';
import 'sign_in_screen.dart';

/// Settings, support, the optional account and data (Figma 10).
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _clearData(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear my data?'),
        content: Text(
          context.read<AccountService>().signedIn
              ? 'This removes your basket, saved carts and scan history from '
                  'this phone and from your account. It can\'t be undone.'
              : 'This removes your basket, saved carts and scan history from '
                  'this phone. It can\'t be undone.',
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
    await context.read<AccountService>().clearData();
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
            TextLink(
              text: Links.supportEmail,
              onTap: () => openLink(context, Links.supportMail()),
            ),
            TextLink(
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
            TextLink(
              text: 'How EcoBasket works',
              onTap: () => openLink(context, Links.about(), sameTab: true),
            ),
            TextLink(
              text: 'How the Green-Score works',
              onTap: () => openLink(context, Links.greenScoreInfo),
            ),
            TextLink(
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
            TextLink(
              text: 'Use my location',
              onTap: () => useMyLocation(context),
            ),
            if (Disposal.hasRulesFor(context.watch<BasketStore>().country)) ...[
              const SizedBox(height: 28),
              const Text('Sorting packaging', style: AppText.section),
              const SizedBox(height: 10),
              const Text(
                'Which bin empty packaging goes in, and what looks like paper '
                'but isn\'t.',
                style: AppText.label,
              ),
              TextLink(
                text: 'Open the sorting guide',
                onTap: () => showSortingGuide(context),
              ),
            ],
            const _AccountSection(),
            if (context.watch<BasketStore>().storageFull) ...[
              const SizedBox(height: 12),
              Text(
                'Your browser\'s storage for EcoBasket is full, so not '
                'everything could be kept on this phone. Deleting saved carts '
                'makes room.',
                style: AppText.small.copyWith(color: AppColors.errorText),
              ),
            ],
            const _InstallSection(),
            const SizedBox(height: 28),
            const Text('Your data', style: AppText.section),
            const SizedBox(height: 10),
            Text(
              context.watch<AccountService>().signedIn
                  ? 'Your basket, carts and scan history are on this phone '
                      'and in your account. Scanned barcodes are sent to '
                      'Open Food Facts to look up the product.'
                  : 'Your basket, carts and scan history stay on this phone. '
                      'Scanned barcodes are sent to Open Food Facts to look '
                      'up the product.',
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
            const SizedBox(height: 18),
            const AboutProject(),
            const SizedBox(height: 18),
            const Text('Legal', style: AppText.section),
            const SizedBox(height: 4),
            TextLink(
              text: 'Privacy policy',
              onTap: () =>
                  openLink(context, Links.privacyPolicy(), sameTab: true),
            ),
            TextLink(
              text: 'Impressum',
              onTap: () => openLink(context, Links.impressum(), sameTab: true),
            ),
          ],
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
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 280),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.navy),
          borderRadius: BorderRadius.circular(12),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            // Fills the width it has, so a long country name in large text
            // wraps the menu instead of running off the screen.
            isExpanded: true,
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

/// "Your account": sign in, or who is signed in, with sign-out and delete.
/// Hidden when this build has no account server.
class _AccountSection extends StatelessWidget {
  const _AccountSection();

  Future<bool> _confirm(BuildContext context,
      {required String title,
      required String message,
      required String action}) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.errorText),
            child: Text(action),
          ),
        ],
      ),
    );
    return ok == true;
  }

  void _say(BuildContext context, String text) =>
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
        content: Text(text),
        behavior: SnackBarBehavior.floating,
      ));

  Future<void> _signOut(BuildContext context, AccountService account) async {
    if (!await _confirm(context,
        title: 'Sign out?',
        message: 'Your data stays in your account and is removed from this '
            'phone. Sign in again to get it back.',
        action: 'Sign out')) {
      return;
    }
    try {
      await account.signOut();
    } on UnsavedChanges {
      if (!context.mounted ||
          !await _confirm(context,
              title: 'Some changes aren\'t saved',
              message: 'They couldn\'t be saved to your account. Check your '
                  'connection and try again. If you sign out now, they will '
                  'be lost.',
              action: 'Sign out anyway')) {
        return;
      }
      await account.signOut(discardUnsaved: true);
    }
    if (context.mounted) _say(context, 'Signed out.');
  }

  Future<void> _delete(BuildContext context, AccountService account) async {
    if (!await _confirm(context,
        title: 'Delete your account?',
        message: 'This deletes your account with all its baskets, carts and '
            'figures, and removes them from this phone. It can\'t be undone.',
        action: 'Delete')) {
      return;
    }
    try {
      await account.deleteAccount();
      if (context.mounted) _say(context, 'Your account was deleted.');
    } catch (_) {
      if (context.mounted) {
        _say(context,
            'Couldn\'t delete your account. Check your connection and try again.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = context.watch<AccountService>();
    if (!account.available) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 28),
        const Text('Your account', style: AppText.section),
        const SizedBox(height: 10),
        if (!account.signedIn) ...[
          const Text(
            'Sign in to keep your baskets and your choices over time, and to '
            'see them on all your devices. No password needed.',
            style: AppText.label,
          ),
          const SizedBox(height: 16),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(190, 48)),
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const SignInScreen())),
            child: const Text('Sign in'),
          ),
        ] else ...[
          Text('Signed in as ${account.email}', style: AppText.label),
          const SizedBox(height: 4),
          Text(
            switch (account.status) {
              SyncStatus.syncing => 'Saving…',
              SyncStatus.failed =>
                'Not saved to your account yet. It will try again.',
              _ => 'Everything is saved to your account.',
            },
            style: AppText.small.copyWith(
                color: account.status == SyncStatus.failed
                    ? AppColors.errorText
                    : AppColors.muted),
          ),
          if (account.status == SyncStatus.failed)
            TextLink(text: 'Try again', onTap: account.retry),
          TextLink(text: 'Sign out', onTap: () => _signOut(context, account)),
          TextLink(
              text: 'Delete my account',
              onTap: () => _delete(context, account)),
        ],
      ],
    );
  }
}

/// How to add EcoBasket to the Home Screen, until it is installed.
class _InstallSection extends StatelessWidget {
  const _InstallSection();

  @override
  Widget build(BuildContext context) {
    final install = context.watch<InstallService?>();
    if (install == null || !install.available) return const SizedBox.shrink();
    final texts = InstallTexts.of(install.way);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 28),
        const Text('Use it like an app', style: AppText.section),
        const SizedBox(height: 10),
        Text(texts.why, style: AppText.label),
        if (install.canPrompt) ...[
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: AppColors.navy,
                  minimumSize: const Size(160, 48)),
              onPressed: () => startInstall(context),
              child: const Text('Install EcoBasket'),
            ),
          ),
        ] else
          TextLink(text: texts.title, onTap: () => showInstallSteps(context)),
      ],
    );
  }
}
