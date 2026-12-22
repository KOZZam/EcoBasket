import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/disposal.dart';
import '../models/product.dart';
import '../services/basket_store.dart';
import '../services/links.dart';
import '../services/visit_counter.dart';
import '../theme/app_theme.dart';
import 'text_link.dart';

/// Which bin each part of the packaging goes in. Hidden in countries whose
/// sorting rules the app doesn't have.
class DisposalSection extends StatelessWidget {
  const DisposalSection(this.product, {super.key});

  final Product product;

  @override
  Widget build(BuildContext context) {
    if (!Disposal.hasRulesFor(context.watch<BasketStore>().country)) {
      return const SizedBox.shrink();
    }
    final disposal = Disposal.of(product);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Which bin in Austria:', style: AppText.section),
          const SizedBox(height: 8),
          if (disposal.warning case final warning?)
            _NoticeBox(title: PaperWarning.title, texts: [warning.text]),
          if (disposal.tearTest)
            const _NoticeBox(
              title: 'Paper or coated carton? Try to tear it',
              texts: [
                'If the empty packaging tears easily, it is paper. Put it in '
                    'the paper bin.',
                'If it doesn\'t, it is coated. Put it in the yellow bin.',
              ],
            ),
          for (final MapEntry(:key, :value) in disposal.places.entries)
            _PlaceRow(key, value.join(', ')),
          if (disposal.depositNote)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text(
                'Look for the deposit logo on plastic bottles and drinks '
                'cans. If it is there, take them back to the shop instead.',
                style: AppText.label,
              ),
            ),
          if (disposal.unknown) ...[
            Text(
              disposal.unknownParts.isEmpty
                  ? 'The packaging material is not known. Use this guide:'
                  : 'The material is not known for: '
                      '${disposal.unknownParts.join(', ')}. Use this guide:',
              style: AppText.label,
            ),
            const SizedBox(height: 12),
            const SortingGuide(),
          ],
          TextLink(
            text: 'Open the sorting guide',
            onTap: () => showSortingGuide(context),
          ),
          TextLink(
            text: 'Official rules: oesterreich.gv.at (in German)',
            onTap: () => openLink(context, Links.sortingRulesAustria),
          ),
        ],
      ),
    );
  }
}

/// The bin for each common material in Austria.
class SortingGuide extends StatelessWidget {
  const SortingGuide({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _PlaceRow(DisposalPlace.yellowBin,
            'Plastic and metal packaging, lids, and drinks cartons'),
        _PlaceRow(
            DisposalPlace.paperBin, 'Paper and cardboard without a coating'),
        _PlaceRow(DisposalPlace.clearGlass, 'Clear glass bottles and jars'),
        _PlaceRow(DisposalPlace.colouredGlass,
            'Coloured glass bottles and jars, even lightly coloured'),
        _PlaceRow(
            DisposalPlace.shop,
            'Plastic bottles and drinks cans with the deposit logo, and '
            'reusable bottles'),
        _NoticeBox(
          title: PaperWarning.title,
          texts: [
            'Milk and juice cartons, coffee cups, and coated frozen-food '
                'boxes have a thin layer of plastic. Put them in the yellow '
                'bin.',
            'Not sure? Try to tear it. Packaging that tears easily is paper '
                'and goes in the paper bin.',
          ],
        ),
      ],
    );
  }
}

/// [SortingGuide] in a sheet, with its sources.
Future<void> showSortingGuide(BuildContext context) {
  VisitCounter.count(VisitEvent.sortingGuide);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.white,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
                header: true,
                child: const Text('Sorting guide for Austria',
                    style: AppText.section)),
            const SizedBox(height: 16),
            const SortingGuide(),
            TextLink(
              text: 'Official rules: oesterreich.gv.at (in German)',
              onTap: () => openLink(context, Links.sortingRulesAustria),
            ),
            TextLink(
              text: 'Coffee cups and tear test: City of Vienna (in German)',
              onTap: () => openLink(context, Links.sortingRulesVienna),
            ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(120, 48)),
                onPressed: () => Navigator.pop(context),
                child: const Text('Got it'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// A place, and what goes there.
class _PlaceRow extends StatelessWidget {
  const _PlaceRow(this.place, this.what);

  final DisposalPlace place;
  final String what;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(place.label, style: AppText.strong),
            Text(what, style: AppText.label),
          ],
        ),
      ),
    );
  }
}

/// A highlighted box for packaging that is easy to sort wrongly.
class _NoticeBox extends StatelessWidget {
  const _NoticeBox({required this.title, required this.texts});

  final String title;
  final List<String> texts;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.orangeMist,
        border: Border.all(color: AppColors.orange, width: 1.5),
        borderRadius: BorderRadius.circular(16),
      ),
      child: MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: AppText.strong.copyWith(fontSize: 16)),
            for (final text in texts)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(text, style: AppText.label),
              ),
          ],
        ),
      ),
    );
  }
}
