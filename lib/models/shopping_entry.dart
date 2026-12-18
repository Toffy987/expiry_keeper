import 'item.dart';

class ShoppingEntry {
  ShoppingEntry({
    required this.id,
    required this.name,
    this.category,
    this.quantity = 1,
    this.checked = false,
    this.sourceItemId,
    this.addedBy,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  final String id;
  String name;
  ItemCategory? category;
  int quantity;
  bool checked;
  String? sourceItemId; // มาจากของที่ใช้หมด/ทิ้ง
  String? addedBy;
  final DateTime createdAt;
  DateTime updatedAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category?.name,
        'quantity': quantity,
        'checked': checked,
        'sourceItemId': sourceItemId,
        'addedBy': addedBy,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory ShoppingEntry.fromJson(Map<String, dynamic> j) => ShoppingEntry(
        id: j['id'] as String,
        name: j['name'] as String,
        category: j['category'] == null
            ? null
            : enumFrom(ItemCategory.values, j['category'], ItemCategory.household),
        quantity: (j['quantity'] as num? ?? 1).toInt(),
        checked: (j['checked'] ?? false) as bool,
        sourceItemId: j['sourceItemId'] as String?,
        addedBy: j['addedBy'] as String?,
        createdAt: DateTime.tryParse((j['createdAt'] ?? '') as String),
        updatedAt: DateTime.tryParse((j['updatedAt'] ?? '') as String),
      );
}
