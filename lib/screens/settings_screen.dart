import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/item.dart';
import '../services/backup_service.dart';
import '../state/app_state.dart';
import '../utils/date_utils.dart';
import '../utils/urgency.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  String _newCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final r = Random.secure();
    return List.generate(8, (_) => chars[r.nextInt(chars.length)]).join();
  }

  Future<String?> _prompt(BuildContext context, String title, {String initial = ''}) {
    final c = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(title),
        content: TextField(controller: c, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('ยกเลิก')),
          FilledButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: const Text('ตกลง')),
        ],
      ),
    );
  }

  Widget _header(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
        child: Text(t, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.teal)),
      );

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.settings;
    final messenger = ScaffoldMessenger.of(context);

    return ListView(padding: const EdgeInsets.only(bottom: 32), children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: Text('ตั้งค่า',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
      ),

      _header('ระยะเตือนล่วงหน้าตามหมวด'),
      for (final c in ItemCategory.values)
        ListTile(
          leading: Icon(c.icon),
          title: Text(c.label),
          trailing: DropdownButton<int>(
            value: s.leadDaysFor(c),
            underline: const SizedBox(),
            items: [
              for (final d in ({...leadOptions, s.leadDaysFor(c)}.toList()..sort()))
                DropdownMenuItem(value: d, child: Text(leadLabel(d))),
            ],
            onChanged: (v) => app.updateSettings((st) => st.leadDays[c.name] = v!),
          ),
        ),
      ListTile(
        leading: const Icon(Icons.alarm),
        title: const Text('เวลาแจ้งเตือนเริ่มต้น'),
        subtitle: const Text('ใช้กับรายการใหม่ (แก้รายชิ้นได้ในฟอร์ม)'),
        trailing: Text(hhmm(s.reminderHour, s.reminderMinute),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        onTap: () async {
          final t = await showTimePicker(
              context: context, initialTime: TimeOfDay(hour: s.reminderHour, minute: s.reminderMinute));
          if (t == null) return;
          await app.updateSettings((st) {
            st.reminderHour = t.hour;
            st.reminderMinute = t.minute;
          });
        },
      ),
      ListTile(
        leading: const Icon(Icons.update),
        title: const Text('ใช้เวลานี้กับทุกรายการที่มีอยู่'),
        onTap: () async {
          await app.applyReminderTimeToAll();
          messenger.showSnackBar(const SnackBar(content: Text('อัปเดตเวลาแจ้งเตือนทั้งหมดแล้ว')));
        },
      ),

      _header('แชร์สต็อกกับคนในบ้าน'),
      if (!app.syncAvailable)
        const ListTile(
          leading: Icon(Icons.cloud_off),
          title: Text('ยังไม่ได้เชื่อม Firebase'),
          subtitle: Text('ตั้งค่า Firebase ตาม README เพื่อเปิดใช้การแชร์ (ใช้งานออฟไลน์ได้ตามปกติ)'),
        )
      else ...[
        ListTile(
          leading: const Icon(Icons.person),
          title: const Text('ชื่อของฉันในบ้าน'),
          subtitle: Text(s.memberName),
          onTap: () async {
            final n = await _prompt(context, 'ชื่อที่จะแสดง', initial: s.memberName);
            if (n != null && n.isNotEmpty) await app.updateSettings((st) => st.memberName = n);
          },
        ),
        if (s.householdCode == null) ...[
          ListTile(
            leading: const Icon(Icons.add_home),
            title: const Text('สร้างบ้านใหม่'),
            onTap: () => app.joinHousehold(_newCode()),
          ),
          ListTile(
            leading: const Icon(Icons.group_add),
            title: const Text('เข้าร่วมด้วยรหัสบ้าน'),
            onTap: () async {
              final code = await _prompt(context, 'ใส่รหัสบ้าน 8 หลัก');
              if (code != null && code.length >= 6) await app.joinHousehold(code);
            },
          ),
        ] else ...[
          ListTile(
            leading: const Icon(Icons.home, color: Colors.teal),
            title: Text('รหัสบ้าน: ${s.householdCode}'),
            subtitle: const Text('ส่งรหัสนี้ให้คนในบ้านเพื่อใช้สต็อกร่วมกัน'),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(
                icon: const Icon(Icons.copy),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: s.householdCode!));
                  messenger.showSnackBar(const SnackBar(content: Text('คัดลอกแล้ว')));
                },
              ),
              IconButton(
                icon: const Icon(Icons.share),
                onPressed: () => Share.share('เข้าร่วมสต็อกของในบ้านด้วยรหัส: ${s.householdCode}'),
              ),
            ]),
          ),
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.red),
            title: const Text('ออกจากบ้านนี้'),
            subtitle: const Text('ข้อมูลในเครื่องยังอยู่ครบ'),
            onTap: app.leaveHousehold,
          ),
        ],
      ],

      _header('ข้อมูลและการสำรอง'),
      ListTile(
        leading: const Icon(Icons.upload_file),
        title: const Text('สำรอง/ส่งออกข้อมูล (JSON)'),
        subtitle: const Text('ส่งเก็บใน Drive, LINE หรืออีเมล เพื่อใช้ตอนย้ายเครื่อง'),
        onTap: () => BackupService.export(app.exportData()),
      ),
      ListTile(
        leading: const Icon(Icons.download),
        title: const Text('นำเข้าข้อมูลสำรอง'),
        onTap: () async {
          try {
            final data = await BackupService.pickFile();
            if (data == null) return;
            final n = await app.importBackup(data);
            messenger.showSnackBar(SnackBar(content: Text('นำเข้าแล้ว $n รายการ')));
          } catch (e) {
            messenger.showSnackBar(SnackBar(content: Text('ไฟล์ไม่ถูกต้อง: $e')));
          }
        },
      ),
      ListTile(
        leading: const Icon(Icons.notifications_active),
        title: const Text('ตั้งเวลาแจ้งเตือนใหม่ทั้งหมด'),
        subtitle: const Text('ใช้เมื่อการแจ้งเตือนหายหลังอัปเดตระบบ'),
        onTap: () async {
          await app.rescheduleAll();
          messenger.showSnackBar(const SnackBar(content: Text('ตั้งเวลาใหม่แล้ว')));
        },
      ),

      _header('วิดเจ็ตหน้าจอโฮม'),
      const ListTile(
        leading: Icon(Icons.widgets),
        title: Text('เพิ่มวิดเจ็ต "ของใกล้หมดอายุ"'),
        subtitle: Text('กดค้างที่หน้าจอโฮม → วิดเจ็ต → เลือก "ของในบ้าน"'),
      ),
    ]);
  }
}
