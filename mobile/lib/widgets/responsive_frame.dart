import 'package:flutter/material.dart';

import '../services/links.dart';
import '../theme/app_theme.dart';
import 'design_canvas.dart';

/// On a wide screen (a computer), shows the app as a phone-sized column in
/// the middle, with the logo and a short introduction beside it. On a phone
/// the app fills the screen as usual.
class ResponsiveFrame extends StatelessWidget {
  const ResponsiveFrame({super.key, required this.child});

  final Widget child;

  /// Widest the app column gets.
  static const appWidth = 430.0;

  /// From this width on, the introduction panel appears.
  static const sidePanelFrom = 960.0;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final width = media.size.width;
    if (width <= appWidth + 80) return child;

    final framed = ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: SizedBox(
        width: appWidth,
        child: MediaQuery(
          data: media.copyWith(
            size: Size(appWidth, media.size.height - 24 - _Footer.height),
            padding: EdgeInsets.zero,
            viewPadding: EdgeInsets.zero,
          ),
          child: child,
        ),
      ),
    );

    return Material(
      color: AppColors.navy,
      child: Padding(
        padding: const EdgeInsets.only(top: 24),
        child: Column(
          children: [
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (width >= sidePanelFrom) ...[
                    const SizedBox(width: 360, child: _Introduction()),
                    const SizedBox(width: 72),
                  ],
                  DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(28),
                      boxShadow: const [
                        BoxShadow(
                            color: AppColors.camera,
                            blurRadius: 40,
                            offset: Offset(0, 12)),
                      ],
                    ),
                    child: framed,
                  ),
                ],
              ),
            ),
            const _Footer(),
          ],
        ),
      ),
    );
  }
}

class _Introduction extends StatelessWidget {
  const _Introduction();

  @override
  Widget build(BuildContext context) {
    const text = TextStyle(
        fontFamily: AppText.body,
        fontSize: 17,
        height: 1.5,
        color: AppColors.white,
        decoration: TextDecoration.none);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          label: 'EcoBasket',
          header: true,
          child: const SizedBox(width: 280, child: Art('logo')),
        ),
        const SizedBox(height: 28),
        const Text(
          'Scan a food barcode and see its Green-Score, from A+ to F. '
          'Keep a basket while you shop and see how many good choices '
          'you made.',
          style: text,
        ),
        const SizedBox(height: 20),
        Text(
          'Works best on your phone: open this page there and add it to '
          'your Home Screen.',
          style: text.copyWith(color: AppColors.lime),
        ),
      ],
    );
  }
}

/// Bottom of the desktop page: the legal pages and who made EcoBasket.
class _Footer extends StatelessWidget {
  const _Footer();

  static const height = 56.0;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _FooterLink('Privacy policy',
              () => openLink(context, Links.privacyPolicy(), sameTab: true)),
          const _Dot(),
          _FooterLink('Impressum',
              () => openLink(context, Links.impressum(), sameTab: true)),
          const _Dot(),
          _FooterLink('made by A.', () => openLink(context, Links.creator)),
        ],
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot();

  @override
  Widget build(BuildContext context) => const ExcludeSemantics(
        child:
            Text('·', style: TextStyle(color: AppColors.white, fontSize: 14)),
      );
}

class _FooterLink extends StatelessWidget {
  const _FooterLink(this.text, this.onTap);

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      link: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Text(
            text,
            style: const TextStyle(
              fontFamily: AppText.body,
              fontSize: 14,
              color: AppColors.white,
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
