import 'package:expiry_keeper/services/ocr_service.dart';
import 'package:expiry_keeper/utils/date_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final ocr = OcrService();
  final y = DateTime.now().year + 1;

  test('EXP/MFG แบบ วัน/เดือน/ปี ค.ศ.', () {
    final r = ocr.parse('MFG 01/02/${y - 1}  EXP 15/07/$y');
    expect(r.expiry, DateTime(y, 7, 15));
    expect(r.mfg, DateTime(y - 1, 2, 1));
  });

  test('ปี พ.ศ. 4 หลัก', () {
    final r = ocr.parse('หมดอายุ 15/07/${y + 543}');
    expect(r.expiry, DateTime(y, 7, 15));
  });

  test('ชื่อเดือนภาษาอังกฤษ', () {
    final r = ocr.parse('BEST BEFORE 15 JUL $y');
    expect(r.expiry, DateTime(y, 7, 15));
  });

  test('เดือน/ปี → สิ้นเดือน', () {
    final r = ocr.parse('EXP 02/$y');
    expect(r.expiry, endOfMonth(y, 2));
  });

  test('PAO 12M', () {
    expect(ocr.parse('12M').paoMonths, 12);
  });

  test('ไม่มีวันที่', () {
    expect(ocr.parse('HELLO WORLD').foundAnything, isFalse);
  });
}
