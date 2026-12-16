import 'package:flutter/material.dart';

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
            size: Size(appWidth, media.size.height - 48),
            padding: EdgeInsets.zero,
            viewPadding: EdgeInsets.zero,
          ),
          child: child,
        ),
      ),
    );

    return ColoredBox(
      color: AppColors.navy,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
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
