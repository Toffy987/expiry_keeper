import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:home_widget/home_widget.dart';
import 'package:provider/provider.dart';

import 'screens/home_screen.dart';
import 'services/notification_service.dart';
import 'services/storage_service.dart';
import 'services/sync_service.dart';
import 'state/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = StorageService();
  await storage.init();
  final notifications = NotificationService();
  await notifications.init();
  final sync = SyncService();
  await sync.init(); // ถ้ายังไม่ตั้งค่า Firebase แอปยังทำงานแบบออฟไลน์ได้ปกติ
  try {
    await HomeWidget.setAppGroupId('group.com.example.expirykeeper'); // iOS App Group
  } catch (_) {}

  final state = AppState(storage, notifications, sync);
  await state.load();
  runApp(ChangeNotifierProvider.value(value: state, child: const ExpiryApp()));
}

class ExpiryApp extends StatelessWidget {
  const ExpiryApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ของในบ้าน',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
      locale: const Locale('th'),
      supportedLocales: const [Locale('th'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const HomeScreen(),
    );
  }
}
