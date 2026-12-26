import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

class SortChips extends StatelessWidget {
  final String value;
  final Map<String, String> options; // key -> label
  final ValueChanged<String> onChanged;

  const SortChips({super.key, required this.value, required this.options, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: options.entries.map((e) {
          final selected = e.key == value;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(e.value),
              selected: selected,
              onSelected: (_) => onChanged(e.key),
            ),
          );
        }).toList(),
      ),
    );
  }
}

/// A white card whose rows show tap feedback.
class ReportCard extends StatelessWidget {
  final double radius;
  final Widget child;
  const ReportCard({super.key, required this.radius, required this.child});

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: const BorderSide(color: AppColors.divider),
    ),
    clipBehavior: Clip.antiAlias,
    child: Padding(padding: const EdgeInsets.all(1), child: child),
  );
}
