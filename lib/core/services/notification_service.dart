import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../l10n/l10n.dart';
import '../models/appointment_models.dart';
import 'demo_mode.dart';
import 'parlour_icon.dart';

class NotificationService {
  NotificationService._();

  @visibleForTesting
  NotificationService.forTest();

  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  bool _launchChecked = false;

  /// The appointment whose notification was tapped, until the app opens it.
  final tappedAppointment = ValueNotifier<int?>(null);

  static const _payloadPrefix = 'appointment:';

  static AndroidNotificationChannel get _appointmentChannel =>
      AndroidNotificationChannel(
    'appointments',
    tr('Appointments'),
    description: tr('Appointment reminders'),
    importance: Importance.high,
  );

  Future<void> initialize() async {
    if (_initialized) return;
    try {
      tz_data.initializeTimeZones();
      _setBestEffortLocalTimezone();

      const settings = InitializationSettings(
        android: AndroidInitializationSettings('@drawable/ic_notification'),
      );
      await _plugin.initialize(
        settings,
        onDidReceiveNotificationResponse: (response) => _onTap(response.payload),
      );
      await _checkLaunch();

      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await android?.createNotificationChannel(_appointmentChannel);
      _initialized = true;
    } catch (e) {
      debugPrint('NotificationService.initialize failed: $e');
    }
  }

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  /// Asks to show notifications, unless that was answered before. Call it when
  /// a reminder is first wanted, so the question makes sense.
  Future<void> askToNotify() async {
    if (demoMode.value) return;
    try {
      await initialize();
      await _android?.requestNotificationsPermission();
    } catch (e) {
      debugPrint('Asking to show notifications failed: $e');
    }
  }

  /// Whether reminders come on time. Otherwise Android may delay them.
  Future<bool> canRemindOnTime() async {
    if (demoMode.value) return true;
    try {
      await initialize();
      return await _android?.canScheduleExactNotifications() ?? true;
    } catch (e) {
      debugPrint('Checking the alarm permission failed: $e');
      return true;
    }
  }

  /// Opens the phone's own page for that, and waits for the user to return.
  Future<void> askToRemindOnTime() async {
    try {
      await _android?.requestExactAlarmsPermission();
    } catch (e) {
      debugPrint('Opening the alarm permission failed: $e');
    }
  }

  /// Finds out whether a tap on a notification started the app. Android keeps
  /// giving the same answer, so it is asked only once.
  Future<void> _checkLaunch() async {
    if (_launchChecked) return;
    _launchChecked = true;
    try {
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        _onTap(launch!.notificationResponse?.payload);
      }
    } catch (e) {
      debugPrint('Checking for a tapped notification failed: $e');
    }
  }

  void _onTap(String? payload) {
    if (payload == null || !payload.startsWith(_payloadPrefix)) return;
    tappedAppointment.value = int.tryParse(payload.substring(_payloadPrefix.length));
  }

  Future<void> scheduleAppointmentReminder(Appointment appointment) async {
    final id = appointment.id;
    if (id == null || demoMode.value) return;
    try {
      await initialize();
      await cancelReminder(id);
      if (appointment.status != AppointmentStatus.pending ||
          appointment.reminderMinutesBefore == null) {
        return;
      }

      final appointmentAt = _appointmentDateTime(appointment);
      final remindAt = appointmentAt.subtract(
        Duration(minutes: appointment.reminderMinutesBefore!),
      );
      if (!remindAt.isAfter(DateTime.now())) return;

      final logo = await ParlourIcon.instance.logoPath();
      final details = NotificationDetails(
        android: AndroidNotificationDetails(
          _appointmentChannel.id,
          _appointmentChannel.name,
          channelDescription: _appointmentChannel.description,
          importance: Importance.high,
          priority: Priority.high,
          largeIcon: logo == null ? null : FilePathAndroidBitmap(logo),
        ),
      );
      final body = [
        if ((appointment.customerName ?? '').trim().isNotEmpty)
          appointment.customerName!.trim(),
        if (appointment.serviceNameSnapshot.trim().isNotEmpty)
          appointment.serviceNameSnapshot.trim(),
        tr('at {startTime}', {'startTime': appointment.startTime}),
      ].join(' • ');

      try {
        await _plugin.zonedSchedule(
          id,
          tr('Appointment Reminder'),
          body,
          tz.TZDateTime.from(remindAt, tz.local),
          details,
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          payload: '$_payloadPrefix$id',
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
        );
      } catch (e) {
        debugPrint('Exact reminder scheduling failed, retrying inexact: $e');
        await _plugin.zonedSchedule(
          id,
          tr('Appointment Reminder'),
          body,
          tz.TZDateTime.from(remindAt, tz.local),
          details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: '$_payloadPrefix$id',
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
        );
      }
    } catch (e) {
      debugPrint('scheduleAppointmentReminder failed for ${appointment.id}: $e');
    }
  }

  Future<void> cancelReminder(int appointmentId) async {
    // A demo appointment may have the same number as a real one.
    if (demoMode.value) return;
    try {
      await initialize();
      await _plugin.cancel(appointmentId);
    } catch (e) {
      debugPrint('cancelReminder failed for $appointmentId: $e');
    }
  }

  Future<void> cancelAll() async {
    try {
      await initialize();
      await _plugin.cancelAll();
    } catch (e) {
      debugPrint('cancelAll failed: $e');
    }
  }

  DateTime _appointmentDateTime(Appointment appointment) {
    final parts = appointment.startTime.split(':');
    final date = DateTime.parse(appointment.appointmentDate);
    final hour = parts.isNotEmpty ? int.tryParse(parts[0]) ?? 0 : 0;
    final minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    return DateTime(date.year, date.month, date.day, hour, minute);
  }

  void _setBestEffortLocalTimezone() {
    try {
      final now = DateTime.now();
      final offset = now.timeZoneOffset;
      tz.Location? offsetMatch;
      final zoneName = now.timeZoneName.toLowerCase();
      for (final entry in tz.timeZoneDatabase.locations.entries) {
        final localNow = tz.TZDateTime.from(now, entry.value);
        if (localNow.timeZoneOffset != offset) continue;
        offsetMatch ??= entry.value;
        final key = entry.key.toLowerCase();
        if (key.contains(zoneName) || zoneName.contains(key.split('/').last)) {
          tz.setLocalLocation(entry.value);
          return;
        }
      }
      if (offsetMatch != null) {
        tz.setLocalLocation(offsetMatch);
      }
    } catch (e) {
      debugPrint('Timezone detection fallback to UTC: $e');
    }
  }
}
