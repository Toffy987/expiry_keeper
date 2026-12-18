import 'package:flutter/material.dart';
import '../models/item.dart';

enum Urgency {
  expired('เลยกำหนด', Color(0xFFB71C1C), Icons.dangerous),
  today('วันนี้', Color(0xFFD32F2F), Icons.error),
  d1('D-1', Color(0xFFE64A19), Icons.warning_amber),
  d3('D-3', Color(0xFFF57C00), Icons.warning_amber),
  d7('D-7', Color(0xFFF9A825), Icons.schedule),
  d30('ภายใน 30 วัน', Color(0xFF7CB342), Icons.event),
  ok('ปลอดภัย', Color(0xFF388E3C), Icons.check_circle),
  unknown('ไม่ระบุวัน', Color(0xFF9E9E9E), Icons.help_outline);

  const Urgency(this.label, this.color, this.icon);
  final String label;
  final Color color;
  final IconData icon;
}

Urgency urgencyOf(int? d) {
  if (d == null) return Urgency.unknown;
  if (d < 0) return Urgency.expired;
  if (d == 0) return Urgency.today;
  if (d <= 1) return Urgency.d1;
  if (d <= 3) return Urgency.d3;
  if (d <= 7) return Urgency.d7;
  if (d <= 30) return Urgency.d30;
  return Urgency.ok;
}

String countdownLabel(int? d) {
  if (d == null) return '—';
  if (d < 0) return 'เลย ${-d} วัน';
  if (d == 0) return 'หมดวันนี้';
  return 'D-$d';
}

/// เรียงตามความเสี่ยง: ใกล้หมดก่อน → ถ้าวันเท่ากัน ยา > ของสด > เครื่องสำอาง
int compareByRisk(Item a, Item b) {
  final da = a.daysLeft, db = b.daysLeft;
  if (da == null && db == null) return a.name.compareTo(b.name);
  if (da == null) return 1;
  if (db == null) return -1;
  if (da != db) return da.compareTo(db);
  return _weight(b.category).compareTo(_weight(a.category));
}

int _weight(ItemCategory c) => switch (c) {
      ItemCategory.medicine => 3,
      ItemCategory.fresh => 2,
      ItemCategory.cosmetic => 1,
      _ => 0,
    };

const leadOptions = [0, 1, 2, 3, 5, 7, 14, 21, 28, 60, 90];

String leadLabel(int d) {
  if (d == 0) return 'เฉพาะวันหมดอายุ';
  if (d >= 7 && d % 7 == 0) return '${d ~/ 7} สัปดาห์';
  return '$d วัน';
}
