import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../core/models/appointment_models.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';

/// Places appointments that share some time side by side. Gives each one its
/// column and how many columns its group needs.
Map<Appointment, (int column, int columns)> placeAppointments(List<Appointment> appointments) {
  final sorted = [...appointments]..sort((a, b) => a.startMinutes.compareTo(b.startMinutes));
  final placed = <Appointment, (int, int)>{};
  var group = <Appointment, int>{};
  var columnEnds = <int>[];

  void closeGroup() {
    group.forEach((a, column) => placed[a] = (column, columnEnds.length));
    group = {};
    columnEnds = [];
  }

  for (final a in sorted) {
    if (columnEnds.isNotEmpty && a.startMinutes >= columnEnds.reduce(max)) closeGroup();
    var column = columnEnds.indexWhere((end) => end <= a.startMinutes);
    if (column == -1) {
      column = columnEnds.length;
      columnEnds.add(0);
    }
    columnEnds[column] = a.endMinutes;
    group[a] = column;
  }
  closeGroup();
  return placed;
}

/// One or more days side by side, with the hours down the left. It shows 8:00
/// to 21:00, and more when an appointment falls outside that.
class AppointmentCalendar extends StatefulWidget {
  final List<DateTime> days;

  /// The day to scroll to when they do not all fit.
  final DateTime focusDay;
  final List<Appointment> appointments;
  final ValueChanged<Appointment> onOpen;

  /// Called with the day and the minutes after midnight of a tapped free time.
  final void Function(DateTime day, int minutes) onBook;

  const AppointmentCalendar({
    super.key,
    required this.days,
    required this.focusDay,
    required this.appointments,
    required this.onOpen,
    required this.onBook,
  });

  static const double hourHeight = 64;

  @override
  State<AppointmentCalendar> createState() => _AppointmentCalendarState();
}

class _AppointmentCalendarState extends State<AppointmentCalendar> {
  static const double hourHeight = AppointmentCalendar.hourHeight;
  static const double _hoursWidth = 44;
  static const double _minDayWidth = 92;
  static const double _headerHeight = 32;

  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _showFocusDay();
  }

  @override
  void didUpdateWidget(AppointmentCalendar old) {
    super.didUpdateWidget(old);
    // Switching between the day and week views keeps this state.
    if (old.days.length != widget.days.length) _showFocusDay();
  }

  /// Scrolls to the focus day once the days are laid out.
  void _showFocusDay() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scroll.hasClients) return;
        final offset = max(0, widget.days.indexOf(widget.focusDay)) * _minDayWidth;
        _scroll.jumpTo(min(offset, _scroll.position.maxScrollExtent));
      });

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppointmentCalendar(:days, :appointments) = widget;
    final firstHour = appointments.fold(8, (h, a) => min(h, a.startMinutes ~/ 60));
    final lastHour = min(24, appointments.fold(21, (h, a) => max(h, (a.endMinutes / 60).ceil())));
    final height = (lastHour - firstHour) * hourHeight;
    final several = days.length > 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr('Tap a free time to book it.'),
          style: context.text.label,
        ),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.only(top: several ? _headerHeight : 0),
              child: SizedBox(
                width: _hoursWidth,
                height: height,
                child: Stack(
                  children: [
                    for (var h = firstHour; h < lastHour; h++)
                      Positioned(
                        top: (h - firstHour) * hourHeight,
                        child: Text(
                          Appointment.timeOf(h * 60),
                          style: context.text.label,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: LayoutBuilder(builder: (context, constraints) {
                final width = max(_minDayWidth, constraints.maxWidth / days.length);
                return SingleChildScrollView(
                  controller: _scroll,
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final day in days)
                        Column(
                          children: [
                            if (several)
                              SizedBox(
                                height: _headerHeight,
                                child: Text(
                                  AppFormatters.format('EEE d', day),
                                  style: context.text.labelStrong.copyWith(color: DateUtils.isSameDay(day, DateTime.now())
                                        ? context.brandColor
                                        : context.colors.textPrimary),
                                ),
                              ),
                            _day(day, width, height, firstHour, lastHour),
                          ],
                        ),
                    ],
                  ),
                );
              }),
            ),
          ],
        ),
      ],
    );
  }

  Widget _day(DateTime day, double width, double height, int firstHour, int lastHour) {
    final date = isoDate(day);
    final placed = placeAppointments(
        widget.appointments.where((a) => a.appointmentDate == date).toList());
    return SizedBox(
      key: ValueKey(date),
      width: width,
      height: height,
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (tap) => widget.onBook(
                day,
                // The half hour that was tapped.
                firstHour * 60 + (tap.localPosition.dy / hourHeight * 2).floor() * 30,
              ),
              child: Column(
                children: [
                  for (var h = firstHour; h < lastHour; h++)
                    Container(
                      height: hourHeight,
                      decoration: BoxDecoration(
                        color: context.colors.surface,
                        border: Border(
                          top: BorderSide(color: context.colors.divider),
                          left: BorderSide(color: context.colors.divider),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          for (final MapEntry(key: a, value: (column, columns)) in placed.entries)
            Positioned(
              top: (a.startMinutes / 60 - firstHour) * hourHeight,
              left: width / columns * column,
              width: width / columns,
              // Short ones stay large enough to tap.
              height: max(24, (a.endMinutes - a.startMinutes) / 60 * hourHeight),
              child: _block(a),
            ),
        ],
      ),
    );
  }

  Widget _block(Appointment a) {
    final color = switch (a.status) {
      AppointmentStatus.pending => context.brandColor,
      AppointmentStatus.completed => context.colors.success,
      AppointmentStatus.notAttended => context.colors.error,
      AppointmentStatus.cancelled => context.colors.textSecondary,
    };
    final name = a.customerName ?? tr('Customer');
    // Seen without relying on the colour.
    final mark = switch (a.status) {
      AppointmentStatus.completed => '✓ ',
      AppointmentStatus.notAttended => '✕ ',
      _ => '',
    };
    return Padding(
      padding: const EdgeInsets.all(1),
      child: Material(
        color: Color.alphaBlend(color.withValues(alpha: 0.15), context.colors.surface),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.small),
          side: BorderSide(color: color),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => widget.onOpen(a),
          child: Semantics(
            label: '$name, ${a.startTime}, ${a.serviceNameSnapshot}, ${a.status.label}',
            excludeSemantics: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Text(
                '$mark$name\n${a.startTime} ${a.serviceNameSnapshot}',
                overflow: TextOverflow.fade,
                style: context.text.labelStrong.copyWith(
                  color: context.colors.textPrimary,
                  decoration: a.status == AppointmentStatus.cancelled
                      ? TextDecoration.lineThrough
                      : null,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
