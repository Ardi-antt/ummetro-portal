import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../models/class_reminder.dart';
import '../models/spada_deadline.dart';

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  static const String _channelId = 'ummetro_class_reminders';
  static const String _channelName = 'Pengingat Jadwal & Absen';
  static const String _channelDesc =
      'Notifikasi pengingat jadwal kuliah, absen SPADA, dan tugas.';

  Future<void> init({
    void Function(String? payload)? onTapNotification,
  }) async {
    if (_initialized) return;

    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Jakarta'));

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    const settings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
    );

    await _plugin.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: (response) {
        onTapNotification?.call(response.payload);
      },
    );

    _initialized = true;
  }

  Future<bool> requestPermissions() async {
    if (Platform.isAndroid) {
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final granted = await androidImpl?.requestNotificationsPermission();
      return granted ?? true;
    }
    if (Platform.isIOS) {
      final iosImpl = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      final granted = await iosImpl?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      return granted ?? false;
    }
    return true;
  }

  NotificationDetails _details() {
    const androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDesc,
      importance: Importance.high,
      priority: Priority.high,
    );
    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );
    return const NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );
  }

  Future<void> showTestNotification() async {
    await init();
    await requestPermissions();
    await _plugin.show(
      id: 999999,
      title: 'Pengingat UMMetro Portal Aktif',
      body: 'Notifikasi lokal siap mengingatkan jadwal absen & tugas Anda.',
      notificationDetails: _details(),
      payload: 'spada',
    );
  }

  Future<void> syncReminder(ClassReminder reminder) async {
    await init();
    if (!reminder.enabled) {
      await _plugin.cancel(id: reminder.notificationId);
      return;
    }

    await requestPermissions();
    final scheduled = _nextInstanceOfDayAndTime(
      reminder.dayOfWeek,
      reminder.hour,
      reminder.minute,
    );

    final portalLabel = reminder.portalTarget == 'siakad' ? 'SIAKAD' : 'SPADA';
    final body = reminder.note.trim().isNotEmpty
        ? '$portalLabel • ${reminder.note.trim()}'
        : 'Saatnya cek absen atau materi di $portalLabel UM Metro.';

    await _plugin.zonedSchedule(
      id: reminder.notificationId,
      title: 'Jadwal: ${reminder.courseName}',
      body: body,
      scheduledDate: scheduled,
      notificationDetails: _details(),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
      payload: reminder.portalTarget,
    );
  }

  Future<void> cancelReminder(int notificationId) async {
    await init();
    await _plugin.cancel(id: notificationId);
  }

  Future<void> syncAll(List<ClassReminder> reminders) async {
    await init();
    for (final item in reminders) {
      await syncReminder(item);
    }
  }

  static int deadlineBaseNotificationId(String deadlineId) {
    var hash = 0;
    for (final code in deadlineId.codeUnits) {
      hash = ((hash * 31) + code) & 0x01FFFFFF;
    }
    return 200000000 + (hash * 4);
  }

  Future<void> cancelDeadlineNotifications(SpadaDeadline deadline) async {
    await init();
    final baseId = deadlineBaseNotificationId(deadline.id);
    await _plugin.cancel(id: baseId);
    await _plugin.cancel(id: baseId + 1);
    await _plugin.cancel(id: baseId + 2);
  }

  Future<int> syncSingleDeadline(SpadaDeadline deadline) async {
    await init();
    await cancelDeadlineNotifications(deadline);
    if (!deadline.enabled) return 0;

    final now = tz.TZDateTime.now(tz.local);
    final due = tz.TZDateTime.fromMillisecondsSinceEpoch(
      tz.local,
      deadline.dueDateMs,
    );
    if (!due.isAfter(now)) return 0;

    await requestPermissions();
    final baseId = deadlineBaseNotificationId(deadline.id);
    final payload = 'spada_url|${deadline.url}';
    var scheduledCount = 0;

    final oneDayBefore = due.subtract(const Duration(hours: 24));
    if (oneDayBefore.isAfter(now.add(const Duration(minutes: 1)))) {
      await _plugin.zonedSchedule(
        id: baseId,
        title: 'Besok Batas ${deadline.typeLabel}: ${deadline.title}',
        body: '${deadline.courseName} • Batas ${deadline.formattedDueDate}',
        scheduledDate: oneDayBefore,
        notificationDetails: _details(),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: payload,
      );
      scheduledCount++;
    }

    final twoHoursBefore = due.subtract(const Duration(hours: 2));
    if (twoHoursBefore.isAfter(now.add(const Duration(minutes: 1)))) {
      await _plugin.zonedSchedule(
        id: baseId + 1,
        title: '2 Jam Lagi! ${deadline.typeLabel}: ${deadline.title}',
        body: '${deadline.courseName} • Segera buka SPADA sebelum ${deadline.formattedDueDate}',
        scheduledDate: twoHoursBefore,
        notificationDetails: _details(),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: payload,
      );
      scheduledCount++;
    } else {
      final fifteenMinsBefore = due.subtract(const Duration(minutes: 15));
      if (fifteenMinsBefore.isAfter(now.add(const Duration(minutes: 1)))) {
        await _plugin.zonedSchedule(
          id: baseId + 2,
          title: '15 Menit Lagi! ${deadline.typeLabel}: ${deadline.title}',
          body: '${deadline.courseName} • Tutup pukul ${deadline.formattedDueDate}',
          scheduledDate: fifteenMinsBefore,
          notificationDetails: _details(),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: payload,
        );
        scheduledCount++;
      }
    }

    return scheduledCount;
  }

  Future<int> syncAllDeadlines(List<SpadaDeadline> deadlines) async {
    await init();
    var total = 0;
    for (final item in deadlines) {
      total += await syncSingleDeadline(item);
    }
    return total;
  }

  tz.TZDateTime _nextInstanceOfDayAndTime(int dayOfWeek, int hour, int minute) {
    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );

    while (scheduled.weekday != dayOfWeek || !scheduled.isAfter(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }
}
