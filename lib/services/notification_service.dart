import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:get/get.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:expense_tracker/models/finance_models.dart';

enum NotificationDeliveryMode { exact, inexactFallback, disabled }

typedef NotificationTapHandler = void Function(Map<String, dynamic> payload);

/// Abstraction over local notifications so scheduling logic is testable
/// without requiring live OS notification channels.
abstract class NotificationDriver {
  Future<bool> initialize(NotificationTapHandler onTap);
  Future<bool> requestNotificationPermission();
  Future<bool> requestExactAlarmPermission();
  Future<bool> hasNotificationPermission();
  Future<bool> hasExactAlarmPermission();
  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime when,
    required bool exact,
    required String payload,
    DateTimeComponents? matchComponents,
  });
  Future<void> cancel(int id);
  Future<void> cancelAll();
  Future<String?> getLaunchPayload();
}

class FlutterNotificationDriver implements NotificationDriver {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  @override
  Future<bool> initialize(NotificationTapHandler onTap) async {
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinInit = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const settings = InitializationSettings(
      android: androidInit,
      iOS: darwinInit,
      macOS: darwinInit,
    );

    final ok = await _plugin.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: (resp) {
        final raw = resp.payload;
        if (raw == null || raw.isEmpty) return;
        try {
          onTap(Map<String, dynamic>.from(jsonDecode(raw) as Map));
        } catch (_) {}
      },
    );

    const channel = AndroidNotificationChannel(
      'kharcha_reminders',
      'Kharcha Reminders',
      description: 'Bills, receivables, payables, loans, and custom alerts',
      importance: Importance.high,
    );
    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);

    return ok ?? true;
  }

  @override
  Future<bool> requestNotificationPermission() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      return (await android?.requestNotificationsPermission()) ?? false;
    }
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      final ios = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      return (await ios?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          )) ??
          false;
    }
    return true;
  }

  @override
  Future<bool> requestExactAlarmPermission() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      return (await android?.requestExactAlarmsPermission()) ?? false;
    }
    return true;
  }

  @override
  Future<bool> hasNotificationPermission() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      return (await android?.areNotificationsEnabled()) ?? false;
    }
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      final ios = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      final perms = await ios?.checkPermissions();
      return perms?.isEnabled ?? false;
    }
    return true;
  }

  @override
  Future<bool> hasExactAlarmPermission() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      return (await android?.canScheduleExactNotifications()) ?? false;
    }
    return true;
  }

  @override
  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime when,
    required bool exact,
    required String payload,
    DateTimeComponents? matchComponents,
  }) async {
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'kharcha_reminders',
        'Kharcha Reminders',
        channelDescription:
            'Bills, receivables, payables, loans, and custom alerts',
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    );

    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: when,
      notificationDetails: details,
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      payload: payload,
      matchDateTimeComponents: matchComponents,
    );
  }

  @override
  Future<void> cancel(int id) => _plugin.cancel(id: id);

  @override
  Future<void> cancelAll() => _plugin.cancelAll();

  @override
  Future<String?> getLaunchPayload() async {
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details?.didNotificationLaunchApp ?? false) {
      return details?.notificationResponse?.payload;
    }
    return null;
  }
}

class NotificationService extends GetxService {
  NotificationService({NotificationDriver? driver})
      : _driver = driver ?? FlutterNotificationDriver();

  final NotificationDriver _driver;
  final notificationGranted = false.obs;
  final exactAlarmGranted = false.obs;
  final isReady = false.obs;
  final currentTimezone = 'UTC'.obs;
  final lastDeliveryMode = NotificationDeliveryMode.disabled.obs;
  final pendingTapPayload = Rxn<Map<String, dynamic>>();

  NotificationTapHandler? onNotificationTap;

  Future<void> init({NotificationTapHandler? onTap}) async {
    onNotificationTap = onTap;
    try {
      tzdata.initializeTimeZones();
      await refreshTimezone();
      final ok = await _driver.initialize(_handleTap);
      isReady.value = ok;
      await refreshPermissionStatus();
      final launchRaw = await _driver.getLaunchPayload();
      if (launchRaw != null && launchRaw.isNotEmpty) {
        try {
          _handleTap(Map<String, dynamic>.from(jsonDecode(launchRaw) as Map));
        } catch (_) {}
      }
    } catch (_) {
      isReady.value = false;
    }
  }

  void _handleTap(Map<String, dynamic> payload) {
    pendingTapPayload.value = payload;
    onNotificationTap?.call(payload);
  }

  Future<void> refreshTimezone() async {
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
      currentTimezone.value = info.identifier;
    } catch (_) {
      tz.setLocalLocation(tz.UTC);
      currentTimezone.value = 'UTC';
    }
  }

  Future<void> refreshPermissionStatus() async {
    try {
      notificationGranted.value = await _driver.hasNotificationPermission();
      exactAlarmGranted.value = await _driver.hasExactAlarmPermission();
      _updateDeliveryMode();
    } catch (_) {
      notificationGranted.value = false;
      exactAlarmGranted.value = false;
      lastDeliveryMode.value = NotificationDeliveryMode.disabled;
    }
  }

  Future<bool> requestPermissions({bool requestExactAlarm = true}) async {
    try {
      final notifOk = await _driver.requestNotificationPermission();
      notificationGranted.value = notifOk;
      if (requestExactAlarm && notifOk) {
        exactAlarmGranted.value = await _driver.requestExactAlarmPermission();
      } else {
        exactAlarmGranted.value = await _driver.hasExactAlarmPermission();
      }
      _updateDeliveryMode();
      return notifOk;
    } catch (_) {
      return false;
    }
  }

  void _updateDeliveryMode() {
    if (!notificationGranted.value) {
      lastDeliveryMode.value = NotificationDeliveryMode.disabled;
    } else if (exactAlarmGranted.value) {
      lastDeliveryMode.value = NotificationDeliveryMode.exact;
    } else {
      lastDeliveryMode.value = NotificationDeliveryMode.inexactFallback;
    }
  }

  int _idFor(String reminderId, int slot) {
    final base = reminderId.hashCode & 0x0FFFFFFF;
    return (base * 10 + slot) & 0x7FFFFFFF;
  }

  DateTimeComponents? _matchComponents(RepeatFrequency repeat) {
    switch (repeat) {
      case RepeatFrequency.daily:
        return DateTimeComponents.time;
      case RepeatFrequency.weekly:
        return DateTimeComponents.dayOfWeekAndTime;
      case RepeatFrequency.monthly:
        return DateTimeComponents.dayOfMonthAndTime;
      case RepeatFrequency.once:
      case RepeatFrequency.yearly:
        return null;
    }
  }

  /// Schedules main alert + pre-due alerts for [reminder].
  /// Returns the list of scheduled notification IDs.
  /// If notification permission is denied, returns [] without throwing.
  Future<List<int>> scheduleReminder(ReminderModel reminder) async {
    await cancelReminder(reminder);
    if (reminder.done || !notificationGranted.value) return const [];

    final baseWhen = reminder.effectiveDateTime;
    final now = DateTime.now();
    final scheduledIds = <int>[];
    final payload = jsonEncode({
      'reminderId': reminder.id,
      'linkedType': reminder.linkedType.name,
      'linkedId': reminder.linkedId,
    });
    final match = _matchComponents(reminder.repeat);
    final useExact = exactAlarmGranted.value;

    // Schedule pre-due alerts
    for (var i = 0; i < reminder.preAlertsMinutes.length; i++) {
      final mins = reminder.preAlertsMinutes[i];
      if (mins <= 0) continue;
      final preWhen = baseWhen.subtract(Duration(minutes: mins));
      if (preWhen.isAfter(now) || match != null) {
        final target = preWhen.isAfter(now)
            ? preWhen
            : now.add(const Duration(seconds: 5));
        final id = _idFor(reminder.id, i + 1);
        await _driver.schedule(
          id: id,
          title: 'Upcoming: ${reminder.title}',
          body: reminder.body.isNotEmpty
              ? reminder.body
              : 'Due in ${_humanOffset(mins)}',
          when: tz.TZDateTime.from(target, tz.local),
          exact: useExact,
          payload: payload,
          matchComponents: match,
        );
        scheduledIds.add(id);
      }
    }

    // Schedule main reminder alert
    if (baseWhen.isAfter(now) || match != null) {
      final target = baseWhen.isAfter(now)
          ? baseWhen
          : _nextOccurrence(baseWhen, reminder.repeat, now);
      if (target != null) {
        final id = _idFor(reminder.id, 0);
        await _driver.schedule(
          id: id,
          title: reminder.title,
          body: reminder.body.isNotEmpty ? reminder.body : 'Kharcha reminder',
          when: tz.TZDateTime.from(target, tz.local),
          exact: useExact,
          payload: payload,
          matchComponents: match,
        );
        scheduledIds.add(id);
      }
    }

    return scheduledIds;
  }

  DateTime? _nextOccurrence(
      DateTime base, RepeatFrequency repeat, DateTime now) {
    var candidate = base;
    for (var i = 0; i < 400; i++) {
      if (candidate.isAfter(now)) return candidate;
      switch (repeat) {
        case RepeatFrequency.once:
          return null;
        case RepeatFrequency.daily:
          candidate = candidate.add(const Duration(days: 1));
        case RepeatFrequency.weekly:
          candidate = candidate.add(const Duration(days: 7));
        case RepeatFrequency.monthly:
          candidate = DateTime(candidate.year, candidate.month + 1,
              candidate.day, candidate.hour, candidate.minute);
        case RepeatFrequency.yearly:
          candidate = DateTime(candidate.year + 1, candidate.month,
              candidate.day, candidate.hour, candidate.minute);
      }
    }
    return null;
  }

  Future<void> cancelReminder(ReminderModel reminder) async {
    for (final id in reminder.notificationIds) {
      await _driver.cancel(id);
    }
    // Also cancel deterministic slots in case IDs weren't persisted yet.
    for (var slot = 0; slot <= reminder.preAlertsMinutes.length; slot++) {
      await _driver.cancel(_idFor(reminder.id, slot));
    }
  }

  Future<List<ReminderModel>> rescheduleAll(
      List<ReminderModel> reminders) async {
    await refreshTimezone();
    await refreshPermissionStatus();
    await _driver.cancelAll();
    final updated = <ReminderModel>[];
    for (final r in reminders) {
      if (r.done) {
        updated.add(r.copyWith(notificationIds: const []));
      } else {
        final ids = await scheduleReminder(r);
        updated.add(r.copyWith(notificationIds: ids));
      }
    }
    return updated;
  }

  String _humanOffset(int minutes) {
    if (minutes >= 1440) {
      final d = minutes ~/ 1440;
      return '$d day${d > 1 ? 's' : ''}';
    }
    if (minutes >= 60) {
      final h = minutes ~/ 60;
      return '$h hour${h > 1 ? 's' : ''}';
    }
    return '$minutes min';
  }
}
