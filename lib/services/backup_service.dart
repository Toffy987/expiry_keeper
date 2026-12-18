import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

class BackupService {
  static Future<void> export(Map<String, dynamic> data) async {
    final dir = await getTemporaryDirectory();
    final n = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final stamp = '${n.year}${two(n.month)}${two(n.day)}_${two(n.hour)}${two(n.minute)}';
    final file = File('${dir.path}/expiry_backup_$stamp.json');
    await file.writeAsString(const JsonEncoder.withIndent(' ').convert(data));
    await Share.shareXFiles([XFile(file.path)], text: 'ไฟล์สำรองข้อมูล "ของในบ้าน"');
  }

  static Future<Map<String, dynamic>?> pickFile() async {
    final r = await FilePicker.platform
        .pickFiles(type: FileType.custom, allowedExtensions: ['json']);
    final path = r?.files.single.path;
    if (path == null) return null;
    return jsonDecode(await File(path).readAsString()) as Map<String, dynamic>;
  }
}
