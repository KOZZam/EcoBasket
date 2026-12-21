import 'package:flutter/material.dart';

import '../services/links.dart';
import '../theme/app_theme.dart';

/// "About the project": who made EcoBasket and how to reach them. Starts
/// closed and opens on a tap. Shown in Settings and beside the app on a
/// computer, where [onDark] makes it white on the night sky.
class AboutProject extends StatefulWidget {
  const AboutProject({super.key, this.onDark = false});

  final bool onDark;

  static const title = 'About the project';

  @override
  State<AboutProject> createState() => _AboutProjectState();
}

class _AboutProjectState extends State<AboutProject> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final colour = widget.onDark ? AppColors.white : AppColors.navy;
    final heading = widget.onDark
        ? const TextStyle(
            fontFamily: AppText.body,
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: AppColors.white,
            decoration: TextDecoration.none)
        : AppText.section;
    final text = widget.onDark
        ? const TextStyle(
            fontFamily: AppText.body,
            fontSize: 15,
            height: 1.5,
            color: AppColors.white,
            decoration: TextDecoration.none)
        : AppText.label;
    final link = text.copyWith(
      fontWeight: FontWeight.w600,
      decoration: TextDecoration.underline,
      decorationColor: AppColors.lime,
      decorationThickness: 2,
    );

    Widget inlineLink(String label, String url) => Semantics(
          link: true,
          child: GestureDetector(
            onTap: () => openLink(context, url),
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: Text(label, style: link),
            ),
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          button: true,
          expanded: _open,
          child: InkWell(
            onTap: () => setState(() => _open = !_open),
            borderRadius: BorderRadius.circular(8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(
                children: [
                  Flexible(child: Text(AboutProject.title, style: heading)),
                  const SizedBox(width: 6),
                  AnimatedRotation(
                    turns: _open ? 0.5 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: Icon(Icons.expand_more, color: colour),
                  ),
                ],
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          alignment: Alignment.topCenter,
          child: !_open
              ? const SizedBox(width: double.infinity)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(style: text, children: [
                        const TextSpan(
                            text: 'EcoBasket is a platform created by '),
                        WidgetSpan(
                          alignment: PlaceholderAlignment.baseline,
                          baseline: TextBaseline.alphabetic,
                          child: inlineLink(
                              'Anastasiia Kozlova', Links.anastasiiaKozlova),
                        ),
                        const TextSpan(text: ' and '),
                        WidgetSpan(
                          alignment: PlaceholderAlignment.baseline,
                          baseline: TextBaseline.alphabetic,
                          child: inlineLink(
                              'Bilyana Yordanova', Links.bilyanaYordanova),
                        ),
                        const TextSpan(
                            text: ' in a passionate attempt to make daily '
                                'sustainability choices in the supermarket '
                                'easier.'),
                      ]),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'We want to keep improving EcoBasket and welcome your '
                      'requests and suggestions by email:',
                      style: text,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child:
                          inlineLink(Links.supportEmail, Links.supportMail()),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}
