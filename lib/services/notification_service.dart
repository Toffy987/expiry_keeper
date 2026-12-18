import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../models/app_settings.dart';
import '../models/item.dart';

class NotificationService {
  final _plugin = FlutterLocalNotificationsPlugin();
  static const _maxItems = 30; // iOS จำกัดคิวแจ้งเตือนไว้ 64 รายการ (ชิ้นละ 2 ครั้ง)

  Future<void> init() async {
    tzdata.initializeTimeZones();
    try {
      tz.setLocalLocation(tz.getLocation(await FlutterTimezone.getLocalTimezone()));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('Asia/Bangkok'));
    }
    await _plugin.initialize(const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    ));
    await _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
  }

  // hash แบบ FNV-1a ให้ id คงที่ข้ามการเปิดแอป
  int _baseId(String id) {
    var h = 0x811c9dc5;
    for (final c in id.codeUnits) {
      h ^= c;
      h = (h * 0x01000193) & 0xFFFFFFFF;
    }
    return (h & 0x0FFFFFFF) * 2;
  }

  Future<void> cancelFor(String itemId) async {
    final b = _baseId(itemId);
    await _plugin.cancel(b);
    await _plugin.cancel(b + 1);
  }

  /// เตือน 2 ครั้งต่อชิ้น: ล่วงหน้าตามระยะที่ตั้ง + วันหมดอายุ (ไม่รัวจนน่ารำคาญ)
  Future<void> scheduleFor(Item item, AppSettings s) async {
    await cancelFor(item.id);
    final exp = item.effectiveExpiry;
    if (!item.reminderEnabled || item.status != ItemStatus.active || exp == null) return;

    final lead = item.reminderDaysBefore ?? s.leadDaysFor(item.category);
    final base = _baseId(item.id);
    final now = tz.TZDateTime.now(tz.local);
    final prefix = item.category == ItemCategory.medicine ? '💊 ' : '';
    final plans = [
      (base, exp.subtract(Duration(days: lead)), '$prefixอีก $lead วัน "${item.name}" จะหมดอายุ'),
      (base + 1, exp, '$prefix"${item.name}" หมดอายุวันนี้'),
    ];

    for (final (id, day, title) in plans) {
      if (lead == 0 && id == base) continue;
      final when = tz.TZDateTime(
          tz.local, day.year, day.month, day.day, item.reminderHour, item.reminderMinute);
      if (when.isBefore(now)) continue;
      await _plugin.zonedSchedule(
        id,
        title,
        '${item.location.label} · เหลือ ${item.quantity} ${item.unit}',
        when,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'expiry_alerts',
            'แจ้งเตือนวันหมดอายุ',
            channelDescription: 'เตือนก่อนของในบ้านหมดอายุ',
            importance: Importance.high,
            priority: Priority.high,
            groupKey: 'expiry',
          ),
          iOS: DarwinNotificationDetails(threadIdentifier: 'expiry'),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        payload: item.id,
      );
    }
  }

  Future<void> rescheduleAll(List<Item> items, AppSettings s) async {
    await _plugin.cancelAll();
    final upcoming = items
        .where((i) =>
            i.status == ItemStatus.active &&
            i.reminderEnabled &&
            (i.daysLeft ?? -1) >= 0)
        .toList()
      ..sort((a, b) => a.effectiveExpiry!.compareTo(b.effectiveExpiry!));
    for (final i in upcoming.take(_maxItems)) {
      await scheduleFor(i, s);
    }
  }
}
