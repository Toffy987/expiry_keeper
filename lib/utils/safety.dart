import '../models/item.dart';

class SafetyWarning {
  const SafetyWarning(this.text, {this.danger = false});
  final String text;
  final bool danger;
}

SafetyWarning? safetyWarningFor(Item i) {
  final d = i.daysLeft;
  if (d == null || i.status != ItemStatus.active) return null;
  switch (i.category) {
    case ItemCategory.medicine:
      if (d < 0) {
        return const SafetyWarning(
            'ยาหมดอายุ ห้ามรับประทาน/ใช้ — นำไปทิ้งที่จุดรับคืนยาของโรงพยาบาลหรือร้านยา ไม่ทิ้งลงชักโครก',
            danger: true);
      }
      if (d <= 7) return const SafetyWarning('ยาใกล้หมดอายุ — สังเกตสี กลิ่น ตะกอน ก่อนใช้ทุกครั้ง');
    case ItemCategory.cosmetic:
      if (d < 0) {
        return SafetyWarning(
            i.expiryFromPao
                ? 'เปิดใช้นานเกินระยะ PAO — เสี่ยงระคายเคือง/เชื้อรา ควรเลิกใช้ โดยเฉพาะรอบดวงตา'
                : 'เครื่องสำอางหมดอายุ ควรเลิกใช้',
            danger: i.expiryFromPao);
      }
    case ItemCategory.fresh:
      if (d < 0) {
        return const SafetyWarning('เลยวันหมดอายุ — ถ้าเป็น "Use by" ไม่ควรรับประทาน และอย่าชิมเพื่อทดสอบ',
            danger: true);
      }
    case ItemCategory.frozen:
      if (d < 0) return const SafetyWarning('คุณภาพอาจลดลง — ตรวจรอยไหม้จากความเย็นและกลิ่นก่อนปรุง');
    case ItemCategory.pantry:
      if (d < 0) {
        return const SafetyWarning(
            'ถ้าเป็น "Best before" อาจยังกินได้แต่คุณภาพลดลง — กระป๋องบวม บุบ หรือรั่ว ห้ามกิน');
      }
    case ItemCategory.household:
      if (d < 0) return const SafetyWarning('ประสิทธิภาพอาจลดลง — ตรวจสอบก่อนใช้');
  }
  return null;
}
