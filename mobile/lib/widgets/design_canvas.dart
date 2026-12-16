import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Lays out [children] in Figma coordinates (for example 393 points wide)
/// and scales the whole group to the available width.
class DesignCanvas extends StatelessWidget {
  const DesignCanvas({
    super.key,
    required this.width,
    required this.height,
    required this.children,
  });

  final double width;
  final double height;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: width / height,
      child: FittedBox(
        fit: BoxFit.contain,
        child: SizedBox(
          width: width,
          height: height,
          child: Stack(clipBehavior: Clip.none, children: children),
        ),
      ),
    );
  }
}

/// A decorative SVG from assets/images, hidden from screen readers.
class Art extends StatelessWidget {
  const Art(this.name, {super.key, this.fit = BoxFit.contain});

  final String name;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
        'assets/images/$name.svg',
        fit: fit,
        excludeFromSemantics: true,
      );
}
