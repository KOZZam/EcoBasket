import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/install_device.dart';
import '../services/install_service.dart';
import '../services/visit_counter.dart';
import '../theme/app_theme.dart';

/// The words for installing EcoBasket on this device.
class InstallTexts {
  const InstallTexts(this.title, this.why, this.steps);

  final String title;
  final String why;
  final List<String> steps;

  static InstallTexts of(InstallWay way) {
    const opensLikeApp = 'EcoBasket then opens like an app, full screen, '
        'with one tap.';
    switch (way) {
      case InstallWay.iosSafari:
        return const InstallTexts(
          'Add EcoBasket to your Home Screen',
          '$opensLikeApp It also keeps your basket safe: Safari may delete '
              'it after 7 days without a visit otherwise.',
          [
            'Tap the Share button: the square with an arrow pointing up. '
                'If you don\'t see it, tap ⋯ first.',
            'Scroll down and tap "Add to Home Screen".',
            'Tap "Add". Open EcoBasket from your Home Screen from now on.',
          ],
        );
      case InstallWay.iosOtherBrowser:
        return const InstallTexts(
          'Add EcoBasket to your Home Screen',
          '$opensLikeApp It also keeps your basket safe: the browser may '
              'delete it after 7 days without a visit otherwise.',
          [
            'Tap the Share button: the square with an arrow pointing up, '
                'in the address bar or in the browser menu.',
            'Tap "Add to Home Screen". If it\'s not there, open '
                'ecobasket.acreative.at in Safari and add it from there.',
            'Tap "Add". Open EcoBasket from your Home Screen from now on.',
          ],
        );
      case InstallWay.android:
        return const InstallTexts(
          'Add EcoBasket to your Home Screen',
          opensLikeApp,
          [
            'Open the browser menu: ⋮ at the top right, or ≡ at the bottom '
                'in Samsung Internet.',
            'Tap "Install app" or "Add to Home screen".',
            'Tap "Install" or "Add". EcoBasket appears with your other apps.',
          ],
        );
      case InstallWay.desktopChromium:
        return const InstallTexts(
          'Install EcoBasket on this computer',
          'EcoBasket then opens in its own window, like an app.',
          [
            'Click the install icon at the right end of the address bar: a '
                'screen with an arrow pointing down.',
            'If there\'s none, open the browser menu (⋮ or …) and look for '
                '"Install EcoBasket" or "Install page as app".',
            'Click "Install".',
          ],
        );
      case InstallWay.macSafari:
        return const InstallTexts(
          'Add EcoBasket to your Dock',
          'EcoBasket then opens in its own window, like an app.',
          [
            'In the menu bar at the top of the screen, choose File › '
                'Add to Dock.',
            'Click "Add".',
          ],
        );
      case InstallWay.none:
        return const InstallTexts(
          'Install EcoBasket',
          'EcoBasket then opens in its own window, like an app.',
          ['Click "Install" when your browser asks.'],
        );
    }
  }
}

/// Installs in one tap where the browser offers it (Chrome and Edge),
/// otherwise shows the steps for this device.
Future<void> startInstall(BuildContext context) async {
  final install = context.read<InstallService?>();
  if (install == null) return;
  VisitCounter.count(VisitEvent.install);
  if (install.canPrompt) {
    final accepted = await install.prompt();
    if (accepted && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('EcoBasket is being installed. Find it with your '
              'other apps.')));
    }
    return;
  }
  await showInstallSteps(context);
}

/// The steps for this device, in a sheet.
Future<void> showInstallSteps(BuildContext context) {
  final texts =
      InstallTexts.of(context.read<InstallService?>()?.way ?? InstallWay.none);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.white,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
                header: true, child: Text(texts.title, style: AppText.section)),
            const SizedBox(height: 8),
            Text(texts.why, style: AppText.label),
            const SizedBox(height: 16),
            for (final (i, step) in texts.steps.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ExcludeSemantics(
                      child: Container(
                        width: 28,
                        height: 28,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                            color: AppColors.lime, shape: BoxShape.circle),
                        child: Text('${i + 1}', style: AppText.strong),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Semantics(
                        label: 'Step ${i + 1}: $step',
                        excludeSemantics: true,
                        child: Text(step, style: AppText.label),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                style: FilledButton.styleFrom(
                    backgroundColor: AppColors.navy,
                    minimumSize: const Size(120, 48)),
                onPressed: () => Navigator.pop(context),
                child: const Text('Got it'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The suggestion on Home, on phones, until the person installs EcoBasket
/// or taps "Not now".
class InstallHintCard extends StatelessWidget {
  const InstallHintCard({super.key});

  @override
  Widget build(BuildContext context) {
    final install = context.watch<InstallService?>();
    if (install == null || !install.showHomeHint) {
      return const SizedBox.shrink();
    }
    final texts = InstallTexts.of(install.way);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
              color: AppColors.navyShadow, blurRadius: 12, offset: Offset(0, 4))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
              header: true, child: Text(texts.title, style: AppText.strong)),
          const SizedBox(height: 4),
          Text(texts.why, style: AppText.label),
          const SizedBox(height: 4),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 4,
            children: [
              TextButton(
                onPressed: install.dismissHint,
                style: TextButton.styleFrom(
                    foregroundColor: AppColors.muted,
                    minimumSize: const Size(48, 48)),
                child: const Text('Not now'),
              ),
              TextButton(
                onPressed: () => startInstall(context),
                style: TextButton.styleFrom(
                    foregroundColor: AppColors.navy,
                    minimumSize: const Size(48, 48),
                    textStyle: const TextStyle(
                        fontFamily: AppText.body, fontWeight: FontWeight.w700)),
                child: Text(install.canPrompt ? 'Install' : 'Show me how'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
