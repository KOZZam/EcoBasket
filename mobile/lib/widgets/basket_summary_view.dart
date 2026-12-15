import 'package:flutter/material.dart';

import '../models/basket.dart';
import '../theme/app_theme.dart';
import 'green_score_badge.dart';

/// How a basket splits across A+ to F, the share rated A or B, and how many
/// products are not rated (plan 2.3).
class BasketSummaryView extends StatelessWidget {
  const BasketSummaryView(this.summary, {super.key});

  final BasketSummary summary;

  @override
  Widget build(BuildContext context) {
    final grades = summary.byGrade.entries.where((e) => e.value > 0).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (summary.goodSharePercent != null)
          Text(
            '${summary.goodSharePercent} rated A or B',
            style: AppText.strong.copyWith(fontSize: 18),
          ),
        if (grades.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              for (final e in grades)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GreenScoreBadge(e.key, size: 28),
                    const SizedBox(width: 4),
                    Text('× ${e.value}', style: AppText.label),
                  ],
                ),
            ],
          ),
        ],
        if (summary.notRated > 0) ...[
          const SizedBox(height: 8),
          Text(
            summary.notRated == 1
                ? '1 product is not rated and not counted.'
                : '${summary.notRated} products are not rated and not counted.',
            style: AppText.small,
          ),
        ],
      ],
    );
  }
}
