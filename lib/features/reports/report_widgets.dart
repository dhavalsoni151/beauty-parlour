import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../shared/widgets/design.dart';

class SortChips extends StatelessWidget {
  final String value;
  final Map<String, String> options; // key -> label
  final ValueChanged<String> onChanged;

  const SortChips({super.key, required this.value, required this.options, required this.onChanged});

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final MapEntry(:key, value: label) in options.entries)
          Padding(
            padding: const EdgeInsets.only(right: AppSpace.s),
            child: ChoiceChip(
              label: Text(label),
              selected: key == value,
              onSelected: (_) => onChanged(key),
            ),
          ),
      ],
    ),
  );
}

/// What a report says first: its main figure, in a sentence and with a few
/// others.
class ReportSummary extends StatelessWidget {
  final String label;
  final String value;
  final String? sentence;
  final Color? color;
  final List<(String, String)> figures;
  const ReportSummary({
    super.key,
    required this.label,
    required this.value,
    this.sentence,
    this.color,
    this.figures = const [],
  });

  @override
  Widget build(BuildContext context) => AppCard(
    divided: true,
    children: [
      Padding(
        padding: const EdgeInsets.all(AppSpace.l),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: AppText.body),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value, style: AppText.amount.copyWith(color: color)),
            ),
            if (sentence != null) Text(sentence!, style: AppText.body),
          ],
        ),
      ),
      if (figures.isNotEmpty)
        Padding(padding: const EdgeInsets.all(AppSpace.l), child: Figures(figures)),
    ],
  );
}

/// One line of a [BarList]. [amount] sets the length of its bar.
typedef BarItem = ({
  String name,
  String value,
  double amount,
  String? detail,
  VoidCallback? onTap,
});

/// Named amounts to compare, each with its exact value and a bar as long as its
/// share of the largest. One colour, because the names tell them apart.
class BarList extends StatelessWidget {
  final List<BarItem> items;
  const BarList(this.items, {super.key});

  @override
  Widget build(BuildContext context) {
    final most = items.fold(0.0, (m, i) => i.amount > m ? i.amount : m);
    return AppCard(
      divided: true,
      children: [
        for (final item in items)
          InkWell(
            onTap: item.onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.l, vertical: AppSpace.m),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: Text(item.name, style: AppText.row)),
                      const SizedBox(width: AppSpace.s),
                      Text(item.value, style: AppText.row),
                      if (item.onTap != null)
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                          color: AppColors.textSecondary,
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.xs),
                  FractionallySizedBox(
                    widthFactor: most <= 0 ? 0 : (item.amount / most).clamp(0.0, 1.0),
                    child: Container(
                      height: 6,
                      decoration: BoxDecoration(
                        color: context.brandColor,
                        borderRadius: const BorderRadius.horizontal(
                          right: Radius.circular(AppRadius.small),
                        ),
                      ),
                    ),
                  ),
                  if (item.detail != null) ...[
                    const SizedBox(height: AppSpace.xs),
                    Text(item.detail!, style: AppText.label),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}
