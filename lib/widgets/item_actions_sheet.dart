import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/item.dart';
import '../screens/item_form_screen.dart';
import '../state/app_state.dart';
import '../utils/date_utils.dart';
import '../utils/safety.dart';
import 'item_card.dart';

Future<void> showItemActions(BuildContext context, Item item) {
  final app = context.read<AppState>();
  final messenger = ScaffoldMessenger.of(context);
  var addToList = true;

  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(builder: (ctx, setSheet) {
      Future<void> finish(ItemStatus s) async {
        Navigator.pop(ctx);
        await app.finish(item, s);
        if (addToList) {
          await app.addShopping(item.name, category: item.category, sourceItemId: item.id);
        }
        final what = s == ItemStatus.consumed ? 'ใช้หมดแล้ว' : 'บันทึกการทิ้ง';
        final extra = addToList ? ' · ใส่ลิสต์ซื้อแล้ว' : '';
        messenger.showSnackBar(SnackBar(content: Text('$what: ${item.name}$extra')));
      }

      Widget info(String k, String v) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
            child: Row(children: [
              SizedBox(width: 120, child: Text(k, style: const TextStyle(color: Colors.grey))),
              Expanded(child: Text(v)),
            ]),
          );

      final warn = safetyWarningFor(item);
      final photo = item.photoPath;
      return SafeArea(
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (photo != null && File(photo).existsSync())
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.file(File(photo), height: 180, width: double.infinity, fit: BoxFit.cover),
                ),
              ),
            ListTile(
              title: Text(item.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              subtitle: Text('${item.category.label} · ${item.location.label}'),
              trailing: UrgencyBadge(daysLeft: item.daysLeft),
            ),
            if (warn != null)
              Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: SafetyBanner(warning: warn)),
            const SizedBox(height: 8),
            info('วันหมดอายุ (EXP)', thDate(item.expiryDate)),
            if (item.mfgDate != null) info('วันผลิต (MFG)', thDate(item.mfgDate)),
            if (item.paoMonths != null) ...[
              info('PAO', '${item.paoMonths} เดือนหลังเปิด'),
              info('เปิดใช้เมื่อ', item.openedDate == null ? 'ยังไม่เปิด' : thDate(item.openedDate)),
            ],
            info('คงเหลือ', '${item.quantity} ${item.unit}'),
            if (item.unitPrice != null) info('ราคา/หน่วย', '฿${item.unitPrice!.toStringAsFixed(0)}'),
            if (item.updatedBy != null) info('อัปเดตล่าสุดโดย', item.updatedBy!),
            const Divider(height: 24),
            SwitchListTile(
              dense: true,
              secondary: const Icon(Icons.add_shopping_cart),
              title: const Text('ใส่ลิสต์ซื้อครั้งถัดไปด้วย'),
              value: addToList,
              onChanged: (v) => setSheet(() => addToList = v),
            ),
            if (item.quantity > 1)
              ListTile(
                leading: const Icon(Icons.remove_circle_outline),
                title: Text('ใช้ไป 1 ${item.unit} (เหลือ ${item.quantity - 1})'),
                onTap: () {
                  Navigator.pop(ctx);
                  app.useOne(item);
                },
              ),
            ListTile(
              leading: const Icon(Icons.check_circle, color: Colors.green),
              title: const Text('ใช้หมดแล้ว'),
              onTap: () => finish(ItemStatus.consumed),
            ),
            ListTile(
              leading: const Icon(Icons.delete, color: Colors.red),
              title: const Text('ทิ้งแล้ว (เสีย/หมดอายุ)'),
              onTap: () => finish(ItemStatus.discarded),
            ),
            if (item.paoMonths != null && item.openedDate == null)
              ListTile(
                leading: const Icon(Icons.lock_open),
                title: const Text('เริ่มเปิดใช้วันนี้ (เริ่มนับ PAO)'),
                onTap: () {
                  Navigator.pop(ctx);
                  app.markOpened(item);
                },
              ),
            ListTile(
              leading: Icon(item.reminderEnabled ? Icons.notifications_off : Icons.notifications_active),
              title: Text(item.reminderEnabled ? 'ปิดการแจ้งเตือนชิ้นนี้' : 'เปิดการแจ้งเตือนชิ้นนี้'),
              onTap: () {
                Navigator.pop(ctx);
                app.toggleReminder(item);
              },
            ),
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('แก้ไข'),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(context, MaterialPageRoute(builder: (_) => ItemFormScreen(item: item)));
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_forever, color: Colors.grey),
              title: const Text('ลบรายการ (บันทึกผิด)'),
              onTap: () async {
                final ok = await showDialog<bool>(
                  context: ctx,
                  builder: (d) => AlertDialog(
                    title: const Text('ลบรายการนี้?'),
                    content: const Text('ข้อมูลจะไม่ถูกนับในสรุปผล'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('ยกเลิก')),
                      FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('ลบ')),
                    ],
                  ),
                );
                if (ok == true && ctx.mounted) {
                  Navigator.pop(ctx);
                  app.deleteItem(item);
                }
              },
            ),
          ]),
        ),
      );
    }),
  );
}
