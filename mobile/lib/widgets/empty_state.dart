import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// A friendly message for a screen with nothing to show yet.
class EmptyState extends StatelessWidget {
  const EmptyState(
      {super.key, required this.title, required this.message, this.action});

  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title, style: AppText.section, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(message,
                style: AppText.label.copyWith(color: AppColors.muted),
                textAlign: TextAlign.center),
            if (action != null) ...[const SizedBox(height: 20), action!],
          ],
        ),
      ),
    );
  }
}
