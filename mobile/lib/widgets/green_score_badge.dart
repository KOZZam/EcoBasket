import 'package:flutter/material.dart';

import '../models/green_score.dart';
import '../theme/app_theme.dart';

/// Shows a Green-Score as its letter, never a colour alone (plan 3.2).
/// Lime for A+ to B, sky blue for C, orange for D to F, grey when not rated.
class GreenScoreBadge extends StatelessWidget {
  const GreenScoreBadge(this.score, {super.key, this.size = 40});

  final GreenScore score;
  final double size;

  static (Color, Color) colours(GreenScore score) => switch (score) {
        GreenScore.aPlus || GreenScore.a || GreenScore.b => (
            AppColors.lime,
            AppColors.navy
          ),
        GreenScore.c => (AppColors.sky, AppColors.navy),
        GreenScore.d || GreenScore.e || GreenScore.f => (
            AppColors.orange,
            AppColors.white
          ),
        _ => (AppColors.placeholder, AppColors.navy),
      };

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = colours(score);
    return Semantics(
      label: score.isRated
          ? 'Green-Score ${score.label}'
          : 'Green-Score not rated',
      excludeSemantics: true,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(size / 4),
        ),
        child: Text(
          score.isRated ? score.label : '–',
          style: TextStyle(
            fontFamily: AppText.heading,
            color: foreground,
            fontSize: size * (score == GreenScore.aPlus ? 0.42 : 0.55),
            height: 1,
          ),
        ),
      ),
    );
  }
}

/// The short verdict next to a score, like the "Ok choice" pill in Figma 5.
class ScoreVerdictPill extends StatelessWidget {
  const ScoreVerdictPill(this.score, {super.key});

  final GreenScore score;

  static String text(GreenScore score) => switch (score) {
        GreenScore.aPlus || GreenScore.a || GreenScore.b => 'Good choice',
        GreenScore.c => 'Ok choice',
        GreenScore.d || GreenScore.e || GreenScore.f => 'High impact',
        _ => 'Not rated',
      };

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = GreenScoreBadge.colours(score);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
          color: background, borderRadius: BorderRadius.circular(8)),
      child: Text(text(score),
          style: TextStyle(
              fontFamily: AppText.body,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: foreground)),
    );
  }
}
