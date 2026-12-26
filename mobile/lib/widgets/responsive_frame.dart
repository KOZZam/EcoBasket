import 'dart:math';

import 'package:flutter/material.dart';

import '../services/links.dart';
import '../theme/app_theme.dart';
import 'about_project.dart';
import 'design_canvas.dart';

/// On a wide screen (a computer), shows the app inside a phone outline in the
/// middle, with the logo and a short introduction beside it. On a phone the
/// app fills the screen as usual.
class ResponsiveFrame extends StatelessWidget {
  const ResponsiveFrame({super.key, required this.child});

  final Widget child;

  /// The phone screen of the Figma frames, in points.
  static const phone = Size(393, 852);

  /// Width of the dark phone edge around the screen.
  static const bezel = 10.0;

  /// From this width on, the introduction panel appears.
  static const sidePanelFrom = 960.0;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final width = media.size.width;
    if (width <= phone.width + 2 * bezel + 80) return child;

    // As tall as the Figma phone, or shorter in a low window.
    final screen = Size(
      phone.width,
      (media.size.height - 24 - _Footer.height - 2 * bezel)
          .clamp(480.0, phone.height),
    );

    final framed = ClipRRect(
      borderRadius: BorderRadius.circular(36),
      child: SizedBox.fromSize(
        size: screen,
        child: MediaQuery(
          data: media.copyWith(
            size: screen,
            padding: EdgeInsets.zero,
            viewPadding: EdgeInsets.zero,
          ),
          child: child,
        ),
      ),
    );

    return Material(
      color: AppColors.navy,
      child: CustomPaint(
        painter: const _StarrySky(),
        child: Padding(
          padding: const EdgeInsets.only(top: 24),
          child: Column(
            children: [
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if (width >= sidePanelFrom) ...[
                      const SizedBox(width: 360, child: _Introduction()),
                      const SizedBox(width: 72),
                    ],
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppColors.camera,
                        border:
                            Border.all(color: AppColors.phoneEdge, width: 1.5),
                        borderRadius: BorderRadius.circular(36 + bezel),
                        boxShadow: const [
                          BoxShadow(
                              color: AppColors.camera,
                              blurRadius: 40,
                              offset: Offset(0, 12)),
                        ],
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(bezel - 1.5),
                        child: framed,
                      ),
                    ),
                  ],
                ),
              ),
              const _Footer(),
            ],
          ),
        ),
      ),
    );
  }
}

/// The night sky of the app's Home screen (Figma 3) across the whole
/// window: small white stars in the same three sizes. The window is cut
/// into squares that each get their own stars, so resizing the window
/// adds or removes stars at the edges but never moves the others.
class _StarrySky extends CustomPainter {
  const _StarrySky();

  static const _tile = 180.0;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (var x = 0; x * _tile < size.width; x++) {
      for (var y = 0; y * _tile < size.height; y++) {
        final random = Random(x * 7919 + y * 104729 + 17);
        final stars = 5 + random.nextInt(4);
        for (var i = 0; i < stars; i++) {
          final centre = Offset((x + random.nextDouble()) * _tile,
              (y + random.nextDouble()) * _tile);
          // Mostly tiny stars, some medium and a few big, as in Figma.
          final pick = random.nextDouble();
          final radius = pick < 0.6 ? 0.6 : (pick < 0.88 ? 1.5 : 2.5);
          paint.color = AppColors.white
              .withValues(alpha: 0.55 + random.nextDouble() * 0.45);
          canvas.drawCircle(centre, radius, paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_StarrySky oldDelegate) => false;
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
    // Scrolls in a low window once "About the project" is open.
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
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
          const SizedBox(height: 20),
          const AboutProject(onDark: true),
        ],
      ),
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
          _FooterLink('How it works',
              () => openLink(context, Links.about(), sameTab: true)),
          const _Dot(),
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
