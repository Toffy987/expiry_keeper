import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/item.dart';
import '../state/app_state.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});
  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  int _days = 30;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final since = _days == 0 ? null : DateTime.now().subtract(Duration(days: _days));
    final items = app.allItems
        .where((i) =>
            (i.consumedQty > 0 || i.discardedQty > 0) &&
            (since == null || (i.closedAt ?? i.updatedAt).isAfter(since)))
        .toList();

    final used = items.fold<int>(0, (s, i) => s + i.consumedQty);
    final wasted = items.fold<int>(0, (s, i) => s + i.discardedQty);
    final usedValue = items.fold<double>(0, (s, i) => s + i.consumedQty * (i.unitPrice ?? 0));
    final wastedValue = items.fold<double>(0, (s, i) => s + i.discardedQty * (i.unitPrice ?? 0));
    final total = used + wasted;
    final rate = total == 0 ? 0.0 : wasted / total;
    final cats = ItemCategory.values.where((c) => items.any((i) => i.category == c)).toList();
    double sumBy(ItemCategory c, bool consumed) => items
        .where((i) => i.category == c)
        .fold<int>(0, (s, i) => s + (consumed ? i.consumedQty : i.discardedQty))
        .toDouble();

    final wasteByName = <String, int>{};
    for (final i in items.where((i) => i.discardedQty > 0)) {
      wasteByName[i.name] = (wasteByName[i.name] ?? 0) + i.discardedQty;
    }
    final top = wasteByName.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    return ListView(padding: const EdgeInsets.all(16), children: [
      Text('สรุปการใช้ & ของเสีย',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
      const SizedBox(height: 12),
      SegmentedButton<int>(
        segments: const [
          ButtonSegment(value: 30, label: Text('30 วัน')),
          ButtonSegment(value: 90, label: Text('90 วัน')),
          ButtonSegment(value: 0, label: Text('ทั้งหมด')),
        ],
        selected: {_days},
        onSelectionChanged: (s) => setState(() => _days = s.first),
      ),
      const SizedBox(height: 16),
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.6,
        children: [
          _Kpi('ใช้ทันก่อนหมดอายุ', '$used ชิ้น', Icons.check_circle, Colors.green),
          _Kpi('ทิ้งไป', '$wasted ชิ้น', Icons.delete, Colors.red),
          _Kpi('มูลค่าที่ใช้ทัน', '฿${usedValue.toStringAsFixed(0)}', Icons.savings, Colors.teal),
          _Kpi('มูลค่าที่ทิ้ง', '฿${wastedValue.toStringAsFixed(0)}', Icons.money_off, Colors.deepOrange),
        ],
      ),
      const SizedBox(height: 12),
      Card(
        child: ListTile(
          leading: Icon(rate > .2 ? Icons.trending_up : Icons.eco,
              color: rate > .2 ? Colors.red : Colors.green, size: 32),
          title: Text('อัตราของเสีย ${(rate * 100).toStringAsFixed(0)}%'),
          subtitle: Text(total == 0
              ? 'ยังไม่มีข้อมูล ลองปัดรายการว่า "ใช้หมด" หรือ "ทิ้ง" เพื่อเริ่มเก็บสถิติ'
              : rate > .2
                  ? 'ทิ้งค่อนข้างเยอะ ลองซื้อทีละน้อยลง หรือวางของใกล้หมดไว้ด้านหน้าตู้'
                  : 'เยี่ยมมาก! ใช้ของได้ทันเกือบทั้งหมด'),
        ),
      ),
      if (cats.isNotEmpty)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('แยกตามหมวด (ชิ้น)', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              SizedBox(
                height: 200,
                child: BarChart(BarChartData(
                  borderData: FlBorderData(show: false),
                  gridData: const FlGridData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 28)),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (v, meta) {
                          final i = v.toInt();
                          if (i < 0 || i >= cats.length) return const SizedBox.shrink();
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Icon(cats[i].icon, size: 18),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: [
                    for (var x = 0; x < cats.length; x++)
                      BarChartGroupData(x: x, barsSpace: 4, barRods: [
                        BarChartRodData(toY: sumBy(cats[x], true), color: Colors.green, width: 10),
                        BarChartRodData(toY: sumBy(cats[x], false), color: Colors.red, width: 10),
                      ]),
                  ],
                )),
              ),
              const SizedBox(height: 8),
              const Row(children: [
                Icon(Icons.square, color: Colors.green, size: 14), Text(' ใช้ทัน   '),
                Icon(Icons.square, color: Colors.red, size: 14), Text(' ทิ้ง'),
              ]),
            ]),
          ),
        ),
      if (top.isNotEmpty)
        Card(
          child: Column(children: [
            const ListTile(
              title: Text('ทิ้งบ่อยที่สุด', style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('รอบหน้าลองซื้อน้อยลง หรือแบ่งแช่แข็งตั้งแต่ซื้อมา'),
            ),
            for (final e in top.take(5))
              ListTile(
                dense: true,
                leading: const Icon(Icons.delete_outline, color: Colors.red),
                title: Text(e.key),
                trailing: Text('${e.value} ชิ้น'),
              ),
          ]),
        ),
    ]);
  }
}

class _Kpi extends StatelessWidget {
  const _Kpi(this.label, this.value, this.icon, this.color);
  final String label, value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: color.withValues(alpha: .08), borderRadius: BorderRadius.circular(14)),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color),
              const SizedBox(height: 4),
              Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color)),
              Text(label, style: const TextStyle(fontSize: 12)),
            ]),
      );
}
