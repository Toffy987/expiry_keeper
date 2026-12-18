import 'package:hive_flutter/hive_flutter.dart';
import '../models/app_settings.dart';
import '../models/item.dart';
import '../models/shopping_entry.dart';

/// เก็บข้อมูลในเครื่อง (ออฟไลน์ 100%)
class StorageService {
  late Box<Map> _items, _shopping, _meta, _barcodes;

  Future<void> init() async {
    await Hive.initFlutter();
    _items = await Hive.openBox<Map>('items');
    _shopping = await Hive.openBox<Map>('shopping');
    _meta = await Hive.openBox<Map>('meta');
    _barcodes = await Hive.openBox<Map>('barcodes');
  }

  static Map<String, dynamic> _m(Map m) => Map<String, dynamic>.from(m);

  List<Item> loadItems() => _items.values.map((m) => Item.fromJson(_m(m))).toList();
  Future<void> putItem(Item i) => _items.put(i.id, i.toJson());
  Future<void> deleteItem(String id) => _items.delete(id);

  List<ShoppingEntry> loadShopping() =>
      _shopping.values.map((m) => ShoppingEntry.fromJson(_m(m))).toList();
  Future<void> putShopping(ShoppingEntry e) => _shopping.put(e.id, e.toJson());
  Future<void> deleteShopping(String id) => _shopping.delete(id);

  AppSettings loadSettings() {
    final m = _meta.get('settings');
    return m == null ? AppSettings() : AppSettings.fromJson(_m(m));
  }

  Future<void> saveSettings(AppSettings s) => _meta.put('settings', s.toJson());

  /// จำสินค้าที่เคยสแกน ซื้อซ้ำครั้งหน้าไม่ต้องพิมพ์ใหม่
  Future<void> rememberBarcode(Item i) => _barcodes.put(i.barcode, {
        'name': i.name,
        'category': i.category.name,
        'location': i.location.name,
        'paoMonths': i.paoMonths,
        'unit': i.unit,
        'unitPrice': i.unitPrice,
      });

  Map<String, dynamic>? recallBarcode(String code) {
    final m = _barcodes.get(code);
    return m == null ? null : _m(m);
  }
}
