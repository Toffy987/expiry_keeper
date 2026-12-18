import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/item.dart';
import '../state/app_state.dart';
import '../utils/urgency.dart';
import '../widgets/item_actions_sheet.dart';
import '../widgets/item_card.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});
  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  StorageLocation? _location;
  ItemCategory? _category;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final all = app.activeItems;
    final items = all
        .where((i) =>
            (_location == null || i.location == _location) &&
            (_category == null || i.category == _category) &&
            (_query.isEmpty || i.name.toLowerCase().contains(_query.toLowerCase())))
        .toList();
    int count(bool Function(int d) test) =>
        all.where((i) => i.daysLeft != null && test(i.daysLeft!)).length;

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Text('ของในบ้าน',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(children: [
          _SummaryTile('เลยกำหนด', count((d) => d < 0), Urgency.expired.color),
          const SizedBox(width: 8),
          _SummaryTile('ภายใน 3 วัน', count((d) => d >= 0 && d <= 3), Urgency.d3.color),
          const SizedBox(width: 8),
          _SummaryTile('ภายใน 7 วัน', count((d) => d > 3 && d <= 7), Urgency.d7.color),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
        child: Row(children: [
          Expanded(
            child: TextField(
              decoration: InputDecoration(
                hintText: 'ค้นหาของในบ้าน...',
                prefixIcon: const Icon(Icons.search),
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(30)),
              ),
              onChanged: (v) => setState(() => _query = v.trim()),
            ),
          ),
          PopupMenuButton<int>(
            tooltip: 'กรองตามหมวด',
            icon: Badge(isLabelVisible: _category != null, child: const Icon(Icons.filter_list)),
            onSelected: (i) => setState(() => _category = i < 0 ? null : ItemCategory.values[i]),
            itemBuilder: (_) => [
              const PopupMenuItem(value: -1, child: Text('ทุกหมวด')),
              for (final c in ItemCategory.values)
                PopupMenuItem(
                  value: c.index,
                  child: Row(children: [Icon(c.icon, size: 20), const SizedBox(width: 8), Text(c.label)]),
                ),
            ],
          ),
        ]),
      ),
      SizedBox(
        height: 48,
        child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              _chip('ทุกที่ (${all.length})', Icons.home_work, _location == null,
                  () => setState(() => _location = null)),
              for (final l in StorageLocation.values)
                if (_location == l || all.any((i) => i.location == l))
                  _chip('${l.label} (${all.where((i) => i.location == l).length})', l.icon, _location == l,
                      () => setState(() => _location = l)),
            ]),
      ),
      Expanded(
        child: items.isEmpty
            ? const _EmptyState()
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
                itemCount: items.length,
                itemBuilder: (context, i) {
                  final item = items[i];
                  return Dismissible(
                    key: ValueKey(item.id),
                    background: _swipeBg(Colors.green, Icons.check, 'ใช้หมดแล้ว', Alignment.centerLeft),
                    secondaryBackground:
                        _swipeBg(Colors.red, Icons.delete_outline, 'ทิ้งแล้ว', Alignment.centerRight),
                    onDismissed: (dir) {
                      final status =
                          dir == DismissDirection.startToEnd ? ItemStatus.consumed : ItemStatus.discarded;
                      app.finish(item, status);
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(SnackBar(
                          content: Text(status == ItemStatus.consumed
                              ? 'ใช้ "${item.name}" หมดแล้ว 👍'
                              : 'บันทึกการทิ้ง "${item.name}"'),
                          action: SnackBarAction(
                            label: 'ใส่ลิสต์ซื้อ',
                            onPressed: () =>
                                app.addShopping(item.name, category: item.category, sourceItemId: item.id),
                          ),
                        ));
                    },
                    child: ItemCard(item: item, onTap: () => showItemActions(context, item)),
                  );
                },
              ),
      ),
    ]);
  }

  Widget _chip(String label, IconData icon, bool selected, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(right: 6),
        child: FilterChip(
          avatar: Icon(icon, size: 18),
          label: Text(label),
          selected: selected,
          showCheckmark: false,
          onSelected: (_) => onTap(),
        ),
      );

  Widget _swipeBg(Color c, IconData icon, String label, Alignment align) => Container(
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        alignment: align,
        decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(14)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: Colors.white),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        ]),
      );
}

class _SummaryTile extends StatelessWidget {
  const _SummaryTile(this.label, this.count, this.color);
  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(color: color.withValues(alpha: .1), borderRadius: BorderRadius.circular(12)),
          child: Column(children: [
            Text('$count', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: color)),
            Text(label, style: TextStyle(fontSize: 12, color: color)),
          ]),
        ),
      );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();
  @override
  Widget build(BuildContext context) => const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.kitchen, size: 64, color: Colors.grey),
            SizedBox(height: 12),
            Text('ยังไม่มีรายการ\nกด "เพิ่มของ" แล้วสแกนฉลากได้เลย',
                textAlign: TextAlign.center, style: TextStyle(color: Colors.grey)),
            SizedBox(height: 8),
            Text('💡 ปัดขวา = ใช้หมด · ปัดซ้าย = ทิ้ง', style: TextStyle(color: Colors.grey, fontSize: 12)),
          ]),
        ),
      );
}
