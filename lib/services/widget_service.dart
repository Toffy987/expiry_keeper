import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';
import '../models/item.dart';

class WidgetService {
  /// ส่งวันหมดอายุ (ไม่ใช่ข้อความสำเร็จรูป) ให้วิดเจ็ตคำนวณ D-x เองทุกวัน
  static Future<void> update(List<Item> activeSorted) async {
    try {
      final top = activeSorted.where((i) => i.effectiveExpiry != null).take(8).map((i) {
        final e = i.effectiveExpiry!;
        return {'n': i.name, 'e': DateTime(e.year, e.month, e.day).millisecondsSinceEpoch};
      }).toList();
      await HomeWidget.saveWidgetData<String>('items_json', jsonEncode(top));
      await HomeWidget.updateWidget(androidName: 'ExpiryWidgetProvider', iOSName: 'ExpiryWidget');
    } catch (e) {
      debugPrint('widget update failed: $e');
    }
  }
}
