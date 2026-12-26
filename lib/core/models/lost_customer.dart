import 'dart:math';

/// A customer who used to come regularly and has stopped.
class LostCustomer {
  final int id;
  final String name;
  final String? phone;
  final DateTime lastVisit;
  final int visitDays;

  /// The middle one of the gaps between their visits, in days.
  final int usualGap;
  const LostCustomer({
    required this.id,
    required this.name,
    this.phone,
    required this.lastVisit,
    required this.visitDays,
    required this.usualGap,
  });

  /// Fewer visits than this don't show a pattern.
  static const minVisitDays = 4;

  /// A shorter absence can be a holiday, even for someone who comes weekly.
  static const minDaysAway = 30;

  /// The usual gap of someone who visited on [days], or null when there is no
  /// regular pattern: at least two in three gaps must be no longer than one and
  /// a half times the usual one. Visits close together don't break a pattern.
  static int? usualGapOf(Iterable<DateTime> days) {
    // Counted in UTC, where every day has 24 hours.
    final sorted = {for (final d in days) DateTime.utc(d.year, d.month, d.day)}.toList()..sort();
    if (sorted.length < minVisitDays) return null;
    final gaps = [
      for (var i = 1; i < sorted.length; i++) sorted[i].difference(sorted[i - 1]).inDays,
    ]..sort();
    final usual = (gaps[gaps.length ~/ 2] + gaps[(gaps.length - 1) ~/ 2]) / 2;
    final inPattern = gaps.where((g) => g <= usual * 1.5).length;
    return inPattern * 3 >= gaps.length * 2 ? usual.round() : null;
  }

  /// Whether [daysAway] is long enough to say that they have stopped coming.
  static bool isLost(int usualGap, int daysAway) => daysAway > max(usualGap * 2, minDaysAway);
}
