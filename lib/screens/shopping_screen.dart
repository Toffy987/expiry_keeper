import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/shopping_entry.dart';
import '../state/app_state.dart';
import '../utils/urgency.dart';
import 'item_form_screen.dart';

class ShoppingScreen extends StatefulWidget {
  const ShoppingScreen({super.key});
  @override
  State<ShoppingScreen> createState() => _ShoppingScreenState();
}

class _ShoppingScreenState extends State<ShoppingScreen> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _add(AppState app) async {
    final name = _ctrl.text.trim();
    if (name.isEmpty) return;
    final stock = app.stockOf(name);
    if (stock != null && stock.qty > 0) {
      final soon = stock.soonestDays != null ? ' (${countdownLabel(stock.soonestDays)})' : '';
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          icon: const Icon(Icons.inventory, color: Colors.orange),
          title: const Text('ที่บ้านยังมีอยู่'),
          content: Text('"$name" ยังเหลือ ${stock.qty} ชิ้น$soon\nยังจะเพิ่มลงลิสต์ไหม?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('ไม่ต้อง')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('เพิ่ม')),
          ],
        ),
      );
      if (ok != true) return;
    }
    await app.addShopping(name);
    _ctrl.clear();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final list = app.shopping;
    final pending = list.where((e) => !e.checked).toList();
    final alreadyHave = pending.where((e) => (app.stockOf(e.name)?.qty ?? 0) > 0).length;

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
        child: Row(children: [
          Expanded(
            child: Text('ลิสต์ซื้อของ',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
          ),
          if (list.any((e) => e.checked))
            TextButton.icon(
              onPressed: app.clearCheckedShopping,
              icon: const Icon(Icons.cleaning_services),
              label: const Text('ล้างที่ซื้อแล้ว'),
            ),
        ]),
      ),
      if (alreadyHave > 0)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Card(
            color: Colors.orange.shade50,
            child: ListTile(
              leading: const Icon(Icons.fact_check, color: Colors.orange),
              title: Text('เช็กก่อนออกจากบ้าน: $alreadyHave รายการยังมีของเหลือ'),
              subtitle: const Text('ดูรายการที่มีป้ายสีส้มด้านล่าง'),
            ),
          ),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: _ctrl,
              decoration: const InputDecoration(
                  hintText: 'เพิ่มของที่ต้องซื้อ...', border: OutlineInputBorder(), isDense: true),
              onSubmitted: (_) => _add(app),
            ),
          ),
          IconButton.filled(onPressed: () => _add(app), icon: const Icon(Icons.add)),
        ]),
      ),
      Expanded(
        child: list.isEmpty
            ? const Center(
                child: Text('ลิสต์ว่าง\nของที่ "ใช้หมด/ทิ้ง" จะถูกเพิ่มมาที่นี่ได้ทันที',
                    textAlign: TextAlign.center, style: TextStyle(color: Colors.grey)))
            : ListView.builder(
                padding: const EdgeInsets.only(bottom: 24),
                itemCount: list.length,
                itemBuilder: (_, i) => _tile(app, list[i]),
              ),
      ),
    ]);
  }

  Widget _tile(AppState app, ShoppingEntry e) {
    final stock = app.stockOf(e.name);
    final hints = <String>[
      if (stock != null && stock.qty > 0)
        'มีในบ้าน ${stock.qty} ชิ้น${stock.soonestDays != null ? ' · ${countdownLabel(stock.soonestDays)}' : ''}',
      if (e.sourceItemId != null) 'จากของที่ใช้หมด/ทิ้ง',
      if (e.addedBy != null) 'โดย ${e.addedBy}',
    ];
    final qty = e.quantity > 1 ? ' ×${e.quantity}' : '';
    return Dismissible(
      key: ValueKey(e.id),
      direction: DismissDirection.endToStart,
      background: Container(
        color: Colors.red,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      onDismissed: (_) => app.removeShopping(e),
      child: ListTile(
        leading: Checkbox(value: e.checked, onChanged: (_) => app.toggleShopping(e)),
        title: Text('${e.name}$qty',
            style: TextStyle(
                decoration: e.checked ? TextDecoration.lineThrough : null,
                color: e.checked ? Colors.grey : null)),
        subtitle: hints.isEmpty
            ? null
            : Text(hints.join(' · '),
                style: TextStyle(
                    color: (stock?.qty ?? 0) > 0 && !e.checked ? Colors.orange.shade800 : Colors.grey,
                    fontSize: 12)),
        trailing: e.checked
            ? IconButton(
                tooltip: 'เพิ่มเข้าสต็อก',
                icon: const Icon(Icons.add_box, color: Colors.teal),
                onPressed: () async {
                  final saved = await Navigator.push<bool>(
                    context,
                    MaterialPageRoute(
                        builder: (_) => ItemFormScreen(prefillName: e.name, prefillCategory: e.category)),
                  );
                  if (saved == true) await app.removeShopping(e);
                },
              )
            : null,
        onTap: () => app.toggleShopping(e),
      ),
    );
  }
}
