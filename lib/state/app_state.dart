import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/app_settings.dart';
import '../models/item.dart';
import '../models/shopping_entry.dart';
import '../services/barcode_service.dart';
import '../services/notification_service.dart';
import '../services/ocr_service.dart';
import '../services/storage_service.dart';
import '../services/sync_service.dart';
import '../services/widget_service.dart';
import '../utils/date_utils.dart';
import '../utils/urgency.dart';

const _uuid = Uuid();

class AppState extends ChangeNotifier {
  AppState(this._storage, this._notifications, this._sync);
  final StorageService _storage;
  final NotificationService _notifications;
  final SyncService _sync;
  final ocr = OcrService();
  final barcode = BarcodeService();

  List<Item> _items = [];
  List<ShoppingEntry> _shopping = [];
  AppSettings settings = AppSettings();

  bool get syncAvailable => _sync.available;
  List<Item> get allItems => List.unmodifiable(_items);
  List<Item> get activeItems =>
      _items.where((i) => i.status == ItemStatus.active).toList()..sort(compareByRisk);
  int get urgentCount => activeItems.where((i) => (i.daysLeft ?? 99) <= 3).length;
  List<ShoppingEntry> get shopping => [..._shopping]
    ..sort((a, b) => a.checked != b.checked
        ? (a.checked ? 1 : -1)
        : b.createdAt.compareTo(a.createdAt));

  Future<void> load() async {
    _items = _storage.loadItems();
    _shopping = _storage.loadShopping();
    settings = _storage.loadSettings();
    if (settings.householdCode != null) await _connect();
    await _notifications.rescheduleAll(_items, settings);
    _changed();
  }

  void _changed() {
    notifyListeners();
    unawaited(WidgetService.update(activeItems));
  }

  void _upsert(Item i) {
    final idx = _items.indexWhere((e) => e.id == i.id);
    if (idx >= 0) {
      _items[idx] = i;
    } else {
      _items.add(i);
    }
  }

  // ---------- Items ----------
  Item newItem({ItemCategory category = ItemCategory.fresh}) => Item(
        id: _uuid.v4(),
        name: '',
        category: category,
        location: category.defaultLocation,
        paoMonths: category.usesPaoByDefault ? 12 : null,
        reminderHour: settings.reminderHour,
        reminderMinute: settings.reminderMinute,
      );

  Future<void> saveItem(Item item) async {
    item
      ..updatedAt = DateTime.now()
      ..updatedBy = settings.memberName;
    _upsert(item);
    notifyListeners(); // อัปเดต UI ทันที (สำคัญกับการปัดทิ้ง Dismissible)
    await _storage.putItem(item);
    if (item.barcode?.isNotEmpty == true) await _storage.rememberBarcode(item);
    await _notifications.scheduleFor(item, settings);
    unawaited(_sync.pushItem(item));
    _changed();
  }

  Future<void> useOne(Item item) async {
    if (item.quantity <= 1) return finish(item, ItemStatus.consumed);
    item
      ..quantity -= 1
      ..consumedQty += 1;
    await saveItem(item);
  }

  Future<void> finish(Item item, ItemStatus status) async {
    if (status == ItemStatus.consumed) {
      item.consumedQty += item.quantity;
    } else {
      item.discardedQty += item.quantity;
    }
    item
      ..quantity = 0
      ..status = status
      ..closedAt = DateTime.now();
    await saveItem(item);
  }

  Future<void> markOpened(Item item) async {
    item.openedDate = today();
    await saveItem(item);
  }

  Future<void> toggleReminder(Item item) async {
    item.reminderEnabled = !item.reminderEnabled;
    await saveItem(item);
  }

  Future<void> deleteItem(Item item) async {
    _items.removeWhere((e) => e.id == item.id);
    notifyListeners();
    await _storage.deleteItem(item.id);
    await _notifications.cancelFor(item.id);
    unawaited(_sync.deleteItem(item.id));
    _changed();
  }

  Map<String, dynamic>? recallBarcode(String code) => _storage.recallBarcode(code);

  // ---------- Shopping ----------
  /// เช็กสต็อกกันซื้อซ้ำ
  ({int qty, int? soonestDays})? stockOf(String name) {
    final key = name.trim().toLowerCase();
    if (key.isEmpty) return null;
    final m = activeItems.where((i) {
      final n = i.name.toLowerCase();
      return n.isNotEmpty && (n.contains(key) || key.contains(n));
    }).toList();
    if (m.isEmpty) return null;
    return (qty: m.fold<int>(0, (s, i) => s + i.quantity), soonestDays: m.first.daysLeft);
  }

  Future<void> addShopping(String name, {ItemCategory? category, String? sourceItemId}) async {
    final key = name.trim().toLowerCase();
    final existing = _shopping.where((e) => !e.checked && e.name.toLowerCase() == key).toList();
    final ShoppingEntry entry;
    if (existing.isNotEmpty) {
      entry = existing.first..quantity += 1;
    } else {
      entry = ShoppingEntry(
          id: _uuid.v4(),
          name: name.trim(),
          category: category,
          sourceItemId: sourceItemId,
          addedBy: settings.memberName);
      _shopping.add(entry);
    }
    entry.updatedAt = DateTime.now();
    notifyListeners();
    await _storage.putShopping(entry);
    unawaited(_sync.pushShopping(entry));
  }

  Future<void> toggleShopping(ShoppingEntry e) async {
    e
      ..checked = !e.checked
      ..updatedAt = DateTime.now();
    notifyListeners();
    await _storage.putShopping(e);
    unawaited(_sync.pushShopping(e));
  }

  Future<void> removeShopping(ShoppingEntry e) async {
    _shopping.removeWhere((x) => x.id == e.id);
    notifyListeners();
    await _storage.deleteShopping(e.id);
    unawaited(_sync.deleteShopping(e.id));
  }

  Future<void> clearCheckedShopping() async {
    for (final e in _shopping.where((e) => e.checked).toList()) {
      await removeShopping(e);
    }
  }

  // ---------- Settings ----------
  Future<void> updateSettings(void Function(AppSettings s) change) async {
    change(settings);
    await _storage.saveSettings(settings);
    await _notifications.rescheduleAll(_items, settings);
    notifyListeners();
  }

  Future<void> applyReminderTimeToAll() async {
    for (final i in _items.where((i) => i.status == ItemStatus.active)) {
      i
        ..reminderHour = settings.reminderHour
        ..reminderMinute = settings.reminderMinute;
      await _storage.putItem(i);
    }
    await _notifications.rescheduleAll(_items, settings);
    notifyListeners();
  }

  Future<void> rescheduleAll() => _notifications.rescheduleAll(_items, settings);

  // ---------- Household sync ----------
  Future<void> joinHousehold(String code) async {
    settings.householdCode = code.trim().toUpperCase();
    await _storage.saveSettings(settings);
    await _connect();
    for (final i in _items) {
      unawaited(_sync.pushItem(i));
    }
    for (final s in _shopping) {
      unawaited(_sync.pushShopping(s));
    }
    notifyListeners();
  }

  Future<void> leaveHousehold() async {
    await _sync.disconnect();
    settings.householdCode = null;
    await _storage.saveSettings(settings);
    notifyListeners();
  }

  Future<void> _connect() => _sync.connect(
        settings.householdCode!,
        onItem: _onRemoteItem,
        onItemRemoved: (id) async {
          _items.removeWhere((e) => e.id == id);
          await _storage.deleteItem(id);
          await _notifications.cancelFor(id);
          _changed();
        },
        onShopping: (r) async {
          final idx = _shopping.indexWhere((e) => e.id == r.id);
          if (idx >= 0 && !_shopping[idx].updatedAt.isBefore(r.updatedAt)) return;
          if (idx >= 0) {
            _shopping[idx] = r;
          } else {
            _shopping.add(r);
          }
          await _storage.putShopping(r);
          notifyListeners();
        },
        onShoppingRemoved: (id) async {
          _shopping.removeWhere((e) => e.id == id);
          await _storage.deleteShopping(id);
          notifyListeners();
        },
      );

  Future<void> _onRemoteItem(Item r) async {
    final idx = _items.indexWhere((e) => e.id == r.id);
    if (idx >= 0 && !_items[idx].updatedAt.isBefore(r.updatedAt)) return; // last-write-wins
    // รูปเก็บเฉพาะเครื่อง: ถ้าไฟล์จากอีกเครื่องไม่มีอยู่ที่นี่ ใช้รูปเดิมแทน
    if (idx >= 0 && r.photoPath != null && !File(r.photoPath!).existsSync()) {
      r.photoPath = _items[idx].photoPath;
    }
    _upsert(r);
    await _storage.putItem(r);
    await _notifications.scheduleFor(r, settings);
    _changed();
  }

  // ---------- Backup ----------
  Map<String, dynamic> exportData() => {
        'app': 'expiry_keeper',
        'version': 1,
        'exportedAt': DateTime.now().toIso8601String(),
        'items': _items.map((e) => e.toJson()).toList(),
        'shopping': _shopping.map((e) => e.toJson()).toList(),
        'settings': settings.toJson(),
      };

  Future<int> importBackup(Map<String, dynamic> data) async {
    var n = 0;
    for (final raw in (data['items'] as List? ?? [])) {
      final r = Item.fromJson(Map<String, dynamic>.from(raw as Map));
      final idx = _items.indexWhere((e) => e.id == r.id);
      if (idx >= 0 && !_items[idx].updatedAt.isBefore(r.updatedAt)) continue;
      _upsert(r);
      await _storage.putItem(r);
      unawaited(_sync.pushItem(r));
      n++;
    }
    for (final raw in (data['shopping'] as List? ?? [])) {
      final r = ShoppingEntry.fromJson(Map<String, dynamic>.from(raw as Map));
      if (_shopping.any((e) => e.id == r.id)) continue;
      _shopping.add(r);
      await _storage.putShopping(r);
    }
    await _notifications.rescheduleAll(_items, settings);
    _changed();
    return n;
  }
}
