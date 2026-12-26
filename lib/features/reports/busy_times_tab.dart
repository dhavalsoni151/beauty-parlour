import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import 'report_widgets.dart';

/// Monday to Sunday, as numbered by [DateTime.weekday].
const weekdayNames = {
  1: 'Monday',
  2: 'Tuesday',
  3: 'Wednesday',
  4: 'Thursday',
  5: 'Friday',
  6: 'Saturday',
  7: 'Sunday',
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
        children: const [
          EmptyState(
            title: 'No Data',
            subtitle: 'No visits or appointments in this period',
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
          title: 'Visits by Day',
          note: 'The average is for each such day in the period.',
          empty: 'No visits in this period.',
          bars: [
            if (visitsByWeekday.isNotEmpty)
              for (final MapEntry(key: day, value: name) in weekdayNames.entries)
                (
                  name,
                  visitsByWeekday[day] ?? 0,
                  'avg ${_average(visitsByWeekday[day] ?? 0, range.countWeekday(day))}',
                ),
          ],
        ),
        const SizedBox(height: 16),
        if (showHours)
          _BarCard(
            title: 'Appointments by Hour',
            note: 'By start time. Cancelled appointments and visits without one are not counted.',
            empty: 'No appointments in this period.',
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
    return ReportCard(
      radius: 16,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              bars.isEmpty ? empty : note,
              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 8),
            for (final (name, count, detail) in bars) _bar(name, count, detail, most),
          ],
        ),
      ),
    );
  }

  Widget _bar(String name, int count, String? detail, int most) {
    // The busiest stand out; the others keep a quieter shade.
    final busiest = count == most;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          SizedBox(
            width: 82,
            child: Text(
              name,
              style: TextStyle(
                fontSize: 12,
                fontWeight: busiest ? FontWeight.w700 : FontWeight.normal,
                color: AppColors.textPrimary,
              ),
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
                    color: busiest ? AppColors.primary : AppColors.primaryLight,
                    borderRadius: const BorderRadius.horizontal(right: Radius.circular(4)),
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
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
                children: [
                  if (detail != null)
                    TextSpan(
                      text: '  $detail',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.normal,
                        color: AppColors.textSecondary,
                      ),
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
