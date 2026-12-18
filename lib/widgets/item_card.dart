import 'dart:io';
import 'package:flutter/material.dart';
import '../models/item.dart';
import '../utils/date_utils.dart';
import '../utils/safety.dart';
import '../utils/urgency.dart';

class ItemThumb extends StatelessWidget {
  const ItemThumb({super.key, required this.item, this.size = 52});
  final Item item;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = item.photoPath;
    if (p != null && File(p).existsSync()) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.file(File(p),
            width: size, height: size, fit: BoxFit.cover, cacheWidth: (size * 3).round()),
      );
    }
    final c = urgencyOf(item.daysLeft).color;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: c.withValues(alpha: .12), borderRadius: BorderRadius.circular(12)),
      child: Icon(item.category.icon, color: c),
    );
  }
}

class UrgencyBadge extends StatelessWidget {
  const UrgencyBadge({super.key, required this.daysLeft});
  final int? daysLeft;

  @override
  Widget build(BuildContext context) {
    final u = urgencyOf(daysLeft);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: u.color, borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(u.icon, size: 14, color: Colors.white),
        const SizedBox(width: 4),
        Text(countdownLabel(daysLeft),
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
      ]),
    );
  }
}

class SafetyBanner extends StatelessWidget {
  const SafetyBanner({super.key, required this.warning});
  final SafetyWarning warning;

  @override
  Widget build(BuildContext context) {
    final c = warning.danger ? Colors.red.shade700 : Colors.orange.shade800;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: c.withValues(alpha: .08),
        border: Border.all(color: c.withValues(alpha: .4)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(warning.danger ? Icons.dangerous : Icons.health_and_safety, color: c, size: 18),
        const SizedBox(width: 6),
        Expanded(child: Text(warning.text, style: TextStyle(color: c, fontSize: 12.5))),
      ]),
    );
  }
}

String itemDateLine(Item i) {
  if (i.paoMonths != null) {
    if (i.openedDate == null) {
      final exp = i.expiryDate != null ? ' · EXP ${thDate(i.expiryDate)}' : '';
      return 'PAO ${i.paoMonths}M · ยังไม่เปิดใช้$exp';
    }
    return 'เปิด ${thDate(i.openedDate)} · PAO ${i.paoMonths}M → ${thDate(i.paoExpiry)}';
  }
  if (i.expiryDate != null) return 'EXP ${thDate(i.expiryDate)}';
  return 'ยังไม่ระบุวันหมดอายุ';
}

class ItemCard extends StatelessWidget {
  const ItemCard({super.key, required this.item, this.onTap});
  final Item item;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final d = item.daysLeft;
    final u = urgencyOf(d);
    final warn = safetyWarningFor(item);
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 5),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: u.color.withValues(alpha: .5), width: d != null && d <= 3 ? 1.5 : .5),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(children: [
            Row(children: [
              ItemThumb(item: item),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                  const SizedBox(height: 2),
                  Text('${item.location.label} · ${item.quantity} ${item.unit}',
                      style: TextStyle(color: Colors.grey.shade600, fontSize: 12.5)),
                  Text(itemDateLine(item), style: const TextStyle(fontSize: 12.5)),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                UrgencyBadge(daysLeft: d),
                if (!item.reminderEnabled)
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Icon(Icons.notifications_off, size: 16, color: Colors.grey),
                  ),
              ]),
            ]),
            if (warn != null) SafetyBanner(warning: warn),
          ]),
        ),
      ),
    );
  }
}
