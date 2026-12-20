import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// An underlined link on its own line.
class TextLink extends StatelessWidget {
  const TextLink({super.key, required this.text, required this.onTap});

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
