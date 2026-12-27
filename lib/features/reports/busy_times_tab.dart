import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/design.dart';

/// Monday to Sunday, as numbered by [DateTime.weekday].
Map<int, String> get weekdayNames => {
  1: tr('Monday'),
  2: tr('Tuesday'),
  3: tr('Wednesday'),
  4: tr('Thursday'),
  5: tr('Friday'),
  6: tr('Saturday'),
  7: tr('Sunday'),
};

/// Which days of the week and hours of the day are busiest.
class BusyTimesTab extends StatelessWidget {
  /// Visits by [DateTime.weekday], and bookings by hour of the day.
  final Map<int, int> visitsByWeekday;
  final Map<int, int> bookingsByHour;
  final DateRange range;

  /// Whether the parlour uses appointments.
  final bool showHours;

  const BusyTimesTab({
    super.key,
    required this.visitsByWeekday,
    required this.bookingsByHour,
    required this.range,
    this.showHours = true,
  });

  @override
  Widget build(BuildContext context) {
    if (visitsByWeekday.isEmpty && bookingsByHour.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          EmptyState(
            title: tr('Nothing to Show'),
            subtitle: tr('No visits or appointments in this period. Choose another one above.'),
            icon: Icons.schedule_rounded,
          ),
        ],
      );
    }
    final hours = bookingsByHour.keys;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _BarCard(
          title: tr('Visits by Day'),
          note: tr('The average is for each such day in the period.'),
          empty: tr('No visits in this period.'),
          bars: [
            if (visitsByWeekday.isNotEmpty)
              for (final MapEntry(key: day, value: name) in weekdayNames.entries)
                (
                  name,
                  visitsByWeekday[day] ?? 0,
                  tr('avg {average}',
                      {'average': _average(visitsByWeekday[day] ?? 0, range.countWeekday(day))}),
                ),
          ],
        ),
        const SizedBox(height: 16),
        if (showHours)
          _BarCard(
            title: tr('Appointments by Hour'),
            note: tr('By start time. Cancelled appointments and visits without one are not counted.'),
            empty: tr('No appointments in this period.'),
            bars: [
              if (hours.isNotEmpty)
                for (var hour = hours.reduce(min); hour <= hours.reduce(max); hour++)
                  (AppFormatters.formatHour(hour), bookingsByHour[hour] ?? 0, null),
            ],
          ),
      ],
    );
  }

  String _average(int visits, int days) => days == 0 ? '0' : (visits / days).toStringAsFixed(1);
}

class _BarCard extends StatelessWidget {
  final String title;
  final String note;
  final String empty;

  /// A name, its count and an optional detail.
  final List<(String, int, String?)> bars;
  const _BarCard({
    required this.title,
    required this.note,
    required this.empty,
    required this.bars,
  });

  @override
  Widget build(BuildContext context) {
    final most = bars.fold(0, (m, bar) => max(m, bar.$2));
    return AppCard(
          children: [
            Text(
              title,
              style: context.text.heading,
            ),
            const SizedBox(height: 4),
            Text(
              bars.isEmpty ? empty : note,
              style: context.text.label,
            ),
            const SizedBox(height: 8),
            for (final (name, count, detail) in bars) _bar(context, name, count, detail, most),
          ],
    );
  }

  Widget _bar(BuildContext context, String name, int count, String? detail, int most) {
    // The busiest stand out; the others keep a quieter shade.
    final busiest = count == most;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          SizedBox(
            width: 82,
            child: Text(
              name,
              style: context.text.label.copyWith(fontWeight: busiest ? FontWeight.w700 : FontWeight.normal, color: context.colors.textPrimary),
            ),
          ),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: count / most,
                child: Container(
                  height: 14,
                  decoration: BoxDecoration(
                    color: busiest ? context.brandColor : context.colors.textSecondary.withValues(alpha: 0.4),
                    borderRadius: const BorderRadius.horizontal(right: Radius.circular(AppRadius.small)),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: detail == null ? 32 : 84,
            child: Text.rich(
              TextSpan(
                text: '$count',
                style: context.text.labelStrong.copyWith(color: context.colors.textPrimary),
                children: [
                  if (detail != null)
                    TextSpan(
                      text: '  $detail',
                      style: context.text.label,
                    ),
                ],
              ),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }
}
