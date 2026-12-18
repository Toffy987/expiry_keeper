import 'dart:math';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import '../utils/date_utils.dart';

class OcrResult {
  OcrResult({this.name, this.expiry, this.mfg, this.paoMonths, required this.rawText});
  final String? name;
  final DateTime? expiry;
  final DateTime? mfg;
  final int? paoMonths;
  final String rawText;
  bool get foundAnything => name != null || expiry != null || mfg != null || paoMonths != null;
}

class _Cand {
  _Cand(this.date, this.start, this.end);
  final DateTime date;
  final int start, end;
  String kind = '?';
}

class OcrService {
  // lazy: สร้างเมื่อสแกนจริงเท่านั้น จึงเทส parse() ได้โดยไม่ต้องมีเครื่องจริง
  late final TextRecognizer _recognizer = TextRecognizer(script: TextRecognitionScript.latin);

  static const _expKeys = ['EXP', 'EXPIRY', 'EXD', 'BBE', 'BB', 'BEST BEFORE', 'BEST BY',
    'USE BY', 'หมดอายุ', 'ควรบริโภคก่อน'];
  static const _mfgKeys = ['MFG', 'MFD', 'PRD', 'PROD', 'MANUFACTURED', 'ผลิต'];
  static const _months = {
    'JAN': 1, 'FEB': 2, 'MAR': 3, 'APR': 4, 'MAY': 5, 'JUN': 6, 'JUL': 7, 'AUG': 8,
    'SEP': 9, 'OCT': 10, 'NOV': 11, 'DEC': 12,
    'ม.ค.': 1, 'ก.พ.': 2, 'มี.ค.': 3, 'เม.ย.': 4, 'พ.ค.': 5, 'มิ.ย.': 6,
    'ก.ค.': 7, 'ส.ค.': 8, 'ก.ย.': 9, 'ต.ค.': 10, 'พ.ย.': 11, 'ธ.ค.': 12,
  };

  Future<OcrResult> scan(String imagePath) async {
    final r = await _recognizer.processImage(InputImage.fromFilePath(imagePath));
    return parse(r.text, lines: r.blocks.expand((b) => b.lines).toList());
  }

  OcrResult parse(String raw, {List<TextLine> lines = const []}) {
    final text = raw.toUpperCase().replaceAll('\n', '  ');
    final cands = _findDates(text);

    // ดูคีย์เวิร์ดที่อยู่หน้าวันที่ ภายในระยะ 25 ตัวอักษร
    for (final c in cands) {
      final before = text.substring(max(0, c.start - 25), c.start);
      final ie = _lastIndexOfAny(before, _expKeys);
      final im = _lastIndexOfAny(before, _mfgKeys);
      if (ie > im) c.kind = 'exp';
      if (im > ie) c.kind = 'mfg';
    }

    DateTime? exp = cands.where((c) => c.kind == 'exp').map((c) => c.date).firstOrNullSafe;
    DateTime? mfg = cands.where((c) => c.kind == 'mfg').map((c) => c.date).firstOrNullSafe;
    final unknown = cands.where((c) => c.kind == '?').map((c) => c.date).toList()..sort();
    exp ??= unknown.isNotEmpty ? unknown.last : null; // วันที่ไกลสุดมักเป็น EXP
    if (mfg == null && unknown.length >= 2) mfg = unknown.first;
    if (exp != null && mfg != null && !mfg.isBefore(exp)) mfg = null;

    // PAO เช่น "12M" (ไอคอนกระปุกเปิดฝา)
    final paoMatch = RegExp(r'(?<![\d/.\-])(\d{1,2})\s?M(?![A-Z])').firstMatch(text);
    final pao = paoMatch == null ? null : int.parse(paoMatch[1]!);

    // ชื่อสินค้า = บรรทัดที่ตัวอักษรใหญ่ที่สุดและไม่ใช่วันที่/คีย์เวิร์ด
    final nameLines = lines.where((l) {
      final t = l.text.trim();
      final u = t.toUpperCase();
      return t.length >= 3 &&
          RegExp(r'[A-Za-zก-๙]').hasMatch(t) &&
          !RegExp(r'\d{1,2}[/.\-]\d{1,2}').hasMatch(t) &&
          ![..._expKeys, ..._mfgKeys, 'LOT', 'BATCH', 'NET', 'WT'].any(u.contains);
    }).toList()
      ..sort((a, b) => b.boundingBox.height.compareTo(a.boundingBox.height));

    return OcrResult(
      name: nameLines.isEmpty ? null : nameLines.first.text.trim(),
      expiry: exp,
      mfg: mfg,
      paoMonths: (pao != null && pao >= 1 && pao <= 60) ? pao : null,
      rawText: raw,
    );
  }

  List<_Cand> _findDates(String t) {
    final out = <_Cand>[];
    bool overlaps(int s, int e) => out.any((c) => s < c.end && e > c.start);
    void add(DateTime? d, Match m) {
      if (d != null && !overlaps(m.start, m.end)) out.add(_Cand(d, m.start, m.end));
    }

    // 2026-07-15
    for (final m in RegExp(r'(\d{4})[/\-.](\d{1,2})[/\-.](\d{1,2})').allMatches(t)) {
      add(_make(_year(m[1]!), int.parse(m[2]!), int.parse(m[3]!)), m);
    }
    // 15/07/2026, 15.07.69, 15 07 26  (ไทยใช้ วัน/เดือน/ปี)
    for (final m in RegExp(r'(?<!\d)(\d{1,2})[/\-. ](\d{1,2})[/\-. ](\d{4}|\d{2})(?!\d)').allMatches(t)) {
      var d = int.parse(m[1]!), mo = int.parse(m[2]!);
      if (mo > 12 && d <= 12) {
        final x = d;
        d = mo;
        mo = x;
      }
      add(_make(_year(m[3]!), mo, d), m);
    }
    final alt = _months.keys.map(RegExp.escape).join('|');
    // 15 JUL 2026 / 15JUL26 / 15 ก.ค. 69
    for (final m in RegExp('(\\d{1,2})\\s*($alt)[A-Z]*\\.?\\s*(\\d{4}|\\d{2})(?!\\d)').allMatches(t)) {
      add(_make(_year(m[3]!), _months[m[2]!]!, int.parse(m[1]!)), m);
    }
    // JUL 2026 → สิ้นเดือน
    for (final m in RegExp('(?<![\\dA-Z])($alt)[A-Z]*\\.?\\s*(\\d{4}|\\d{2})(?!\\d)').allMatches(t)) {
      final y = _year(m[2]!);
      if (y != null) add(endOfMonth(y, _months[m[1]!]!), m);
    }
    // 07/2026 → สิ้นเดือน
    for (final m in RegExp(r'(?<![\d/.\-])(\d{1,2})[/\-.](\d{4})(?!\d)').allMatches(t)) {
      final mo = int.parse(m[1]!);
      final y = _year(m[2]!);
      if (y != null && mo >= 1 && mo <= 12) add(endOfMonth(y, mo), m);
    }
    out.sort((a, b) => a.start.compareTo(b.start));
    return out;
  }

  /// รองรับ ค.ศ./พ.ศ. ทั้ง 2 และ 4 หลัก (เช่น 69 → 2569 → 2026)
  int? _year(String s) {
    final now = DateTime.now().year;
    bool ok(int y) => y >= now - 10 && y <= now + 15;
    var y = int.parse(s);
    if (s.length == 2) {
      if (ok(2000 + y)) return 2000 + y;
      if (ok(2500 + y - 543)) return 2500 + y - 543;
      return null;
    }
    if (y > 2400) y -= 543;
    return ok(y) ? y : null;
  }

  DateTime? _make(int? y, int m, int d) {
    if (y == null || m < 1 || m > 12 || d < 1 || d > 31) return null;
    final dt = DateTime(y, m, d);
    return dt.month == m ? dt : null;
  }

  int _lastIndexOfAny(String s, List<String> keys) =>
      keys.map((k) => s.lastIndexOf(k)).fold(-1, max);
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNullSafe => isEmpty ? null : first;
}
