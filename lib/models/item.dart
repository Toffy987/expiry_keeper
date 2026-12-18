import 'package:flutter/material.dart';
import '../utils/date_utils.dart';

T enumFrom<T extends Enum>(List<T> values, Object? name, T fallback) =>
    values.firstWhere((e) => e.name == name, orElse: () => fallback);

enum StorageLocation {
  fridge('ตู้เย็น', Icons.kitchen),
  freezer('ช่องฟรีซ', Icons.ac_unit),
  pantry('ตู้กับข้าว', Icons.inventory_2),
  medicineCabinet('ตู้ยา', Icons.medical_services),
  vanity('โต๊ะเครื่องแป้ง', Icons.spa),
  bathroom('ห้องน้ำ', Icons.bathtub),
  other('อื่น ๆ', Icons.home);

  const StorageLocation(this.label, this.icon);
  final String label;
  final IconData icon;
}

enum ItemCategory {
  fresh('ของสด', Icons.eco, 2, StorageLocation.fridge, false),
  frozen('ของแช่แข็ง', Icons.ac_unit, 7, StorageLocation.freezer, false),
  pantry('ของแห้ง/กระป๋อง', Icons.rice_bowl, 14, StorageLocation.pantry, false),
  medicine('ยา/อาหารเสริม', Icons.medication, 28, StorageLocation.medicineCabinet, false),
  cosmetic('เครื่องสำอาง/สกินแคร์', Icons.face_retouching_natural, 14, StorageLocation.vanity, true),
  household('ของใช้ในบ้าน', Icons.cleaning_services, 14, StorageLocation.other, false);

  const ItemCategory(this.label, this.icon, this.defaultLeadDays, this.defaultLocation, this.usesPaoByDefault);
  final String label;
  final IconData icon;
  final int defaultLeadDays; // ของสดเตือน 1–3 วัน, ยา/เครื่องสำอางเตือน 2–4 สัปดาห์
  final StorageLocation defaultLocation;
  final bool usesPaoByDefault;
}

enum ItemStatus { active, consumed, discarded }

class Item {
  Item({
    required this.id,
    required this.name,
    required this.category,
    required this.location,
    this.expiryDate,
    this.mfgDate,
    this.openedDate,
    this.paoMonths,
    this.quantity = 1,
    this.unit = 'ชิ้น',
    this.unitPrice,
    this.photoPath,
    this.barcode,
    this.note,
    this.reminderEnabled = true,
    this.reminderDaysBefore,
    this.reminderHour = 9,
    this.reminderMinute = 0,
    this.status = ItemStatus.active,
    this.consumedQty = 0,
    this.discardedQty = 0,
    DateTime? createdAt,
    DateTime? updatedAt,
    this.closedAt,
    this.updatedBy,
  })  : createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  final String id;
  String name;
  ItemCategory category;
  StorageLocation location;
  DateTime? expiryDate; // EXP / BBE บนฉลาก
  DateTime? mfgDate;
  DateTime? openedDate; // วันที่เปิดใช้ (สำหรับ PAO)
  int? paoMonths; // Period After Opening เช่น 12M
  int quantity;
  String unit;
  double? unitPrice;
  String? photoPath;
  String? barcode;
  String? note;
  bool reminderEnabled;
  int? reminderDaysBefore; // null = ใช้ค่าตามหมวด
  int reminderHour;
  int reminderMinute;
  ItemStatus status;
  int consumedQty;
  int discardedQty;
  final DateTime createdAt;
  DateTime updatedAt;
  DateTime? closedAt;
  String? updatedBy;

  DateTime? get paoExpiry =>
      (openedDate != null && paoMonths != null) ? addMonths(openedDate!, paoMonths!) : null;

  /// วันหมดอายุจริง = วันที่มาถึงก่อน ระหว่าง EXP บนฉลาก กับ วันเปิด + PAO
  DateTime? get effectiveExpiry {
    final dates = [expiryDate, paoExpiry].whereType<DateTime>().toList()..sort();
    return dates.isEmpty ? null : dates.first;
  }

  bool get expiryFromPao =>
      paoExpiry != null && (expiryDate == null || paoExpiry!.isBefore(expiryDate!));

  int? get daysLeft {
    final e = effectiveExpiry;
    return e == null ? null : daysBetween(DateTime.now(), e);
  }

  static String? _d(DateTime? d) => d?.toIso8601String();
  static DateTime? _p(Object? s) => s == null ? null : DateTime.tryParse(s as String);

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category.name,
        'location': location.name,
        'expiryDate': _d(expiryDate),
        'mfgDate': _d(mfgDate),
        'openedDate': _d(openedDate),
        'paoMonths': paoMonths,
        'quantity': quantity,
        'unit': unit,
        'unitPrice': unitPrice,
        'photoPath': photoPath,
        'barcode': barcode,
        'note': note,
        'reminderEnabled': reminderEnabled,
        'reminderDaysBefore': reminderDaysBefore,
        'reminderHour': reminderHour,
        'reminderMinute': reminderMinute,
        'status': status.name,
        'consumedQty': consumedQty,
        'discardedQty': discardedQty,
        'createdAt': _d(createdAt),
        'updatedAt': _d(updatedAt),
        'closedAt': _d(closedAt),
        'updatedBy': updatedBy,
      };

  factory Item.fromJson(Map<String, dynamic> j) => Item(
        id: j['id'] as String,
        name: (j['name'] ?? '') as String,
        category: enumFrom(ItemCategory.values, j['category'], ItemCategory.fresh),
        location: enumFrom(StorageLocation.values, j['location'], StorageLocation.other),
        expiryDate: _p(j['expiryDate']),
        mfgDate: _p(j['mfgDate']),
        openedDate: _p(j['openedDate']),
        paoMonths: (j['paoMonths'] as num?)?.toInt(),
        quantity: (j['quantity'] as num? ?? 1).toInt(),
        unit: (j['unit'] ?? 'ชิ้น') as String,
        unitPrice: (j['unitPrice'] as num?)?.toDouble(),
        photoPath: j['photoPath'] as String?,
        barcode: j['barcode'] as String?,
        note: j['note'] as String?,
        reminderEnabled: (j['reminderEnabled'] ?? true) as bool,
        reminderDaysBefore: (j['reminderDaysBefore'] as num?)?.toInt(),
        reminderHour: (j['reminderHour'] as num? ?? 9).toInt(),
        reminderMinute: (j['reminderMinute'] as num? ?? 0).toInt(),
        status: enumFrom(ItemStatus.values, j['status'], ItemStatus.active),
        consumedQty: (j['consumedQty'] as num? ?? 0).toInt(),
        discardedQty: (j['discardedQty'] as num? ?? 0).toInt(),
        createdAt: _p(j['createdAt']),
        updatedAt: _p(j['updatedAt']),
        closedAt: _p(j['closedAt']),
        updatedBy: j['updatedBy'] as String?,
      );

  Item copy() => Item.fromJson(toJson());
}
