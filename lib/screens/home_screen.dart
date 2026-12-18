import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../state/app_state.dart';
import 'inventory_screen.dart';
import 'item_form_screen.dart';
import 'settings_screen.dart';
import 'shopping_screen.dart';
import 'stats_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  void _showAddSheet() {
    void go(AddMode mode) {
      Navigator.pop(context);
      Navigator.push(context, MaterialPageRoute(builder: (_) => ItemFormScreen(startWith: mode)));
    }

    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (_) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.document_scanner),
            title: const Text('สแกนฉลาก (AI OCR)'),
            subtitle: const Text('ถ่ายฉลาก ดึงวันหมดอายุและชื่อให้อัตโนมัติ'),
            onTap: () => go(AddMode.ocr),
          ),
          ListTile(
            leading: const Icon(Icons.qr_code_scanner),
            title: const Text('สแกนบาร์โค้ด'),
            subtitle: const Text('ของที่เคยซื้อ จะเติมข้อมูลให้ทันที'),
            onTap: () => go(AddMode.barcode),
          ),
          ListTile(
            leading: const Icon(Icons.edit_note),
            title: const Text('กรอกเองแบบเร็ว'),
            onTap: () => go(AddMode.manual),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final urgent = app.urgentCount;
    final shop = app.shopping.where((e) => !e.checked).length;
    return Scaffold(
      body: SafeArea(
        child: IndexedStack(index: _tab, children: const [
          InventoryScreen(),
          ShoppingScreen(),
          StatsScreen(),
          SettingsScreen(),
        ]),
      ),
      floatingActionButton: _tab == 0
          ? FloatingActionButton.extended(
              onPressed: _showAddSheet, icon: const Icon(Icons.add), label: const Text('เพิ่มของ'))
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          NavigationDestination(
              icon: Badge(isLabelVisible: urgent > 0, label: Text('$urgent'), child: const Icon(Icons.kitchen)),
              label: 'สต็อก'),
          NavigationDestination(
              icon: Badge(isLabelVisible: shop > 0, label: Text('$shop'), child: const Icon(Icons.shopping_cart)),
              label: 'ลิสต์ซื้อ'),
          const NavigationDestination(icon: Icon(Icons.insights), label: 'สรุปผล'),
          const NavigationDestination(icon: Icon(Icons.settings), label: 'ตั้งค่า'),
        ],
      ),
    );
  }
}
