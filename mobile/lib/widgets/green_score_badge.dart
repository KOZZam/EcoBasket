import 'package:flutter/material.dart';

import '../models/green_score.dart';

/// Shows a Green-Score as its letter, never a colour alone.
/// Task 3.2 restyles this to the Figma design.
class GreenScoreBadge extends StatelessWidget {
  const GreenScoreBadge(this.score, {super.key, this.size = 40});

  final GreenScore score;
  final double size;

  @override
  Widget build(BuildContext context) {
    final rated = score.isRated;
    return Semantics(
      label: rated ? 'Green-Score ${score.label}' : 'Green-Score not rated',
      excludeSemantics: true,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: rated ? const Color(0xFF0C1739) : Colors.grey[300],
          borderRadius: BorderRadius.circular(size / 5),
        ),
        child: Text(
          rated ? score.label : '–',
          style: TextStyle(
            color: rated ? Colors.white : Colors.grey[700],
            fontSize: size * 0.42,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}
