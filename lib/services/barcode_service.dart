import 'dart:convert';
import 'package:http/http.dart' as http;

class BarcodeService {
  /// ค้นชื่อจาก Open Food Facts (ฟรี, มีสินค้าไทยบางส่วน)
  Future<String?> lookupName(String code) async {
    try {
      final uri = Uri.parse(
          'https://world.openfoodfacts.org/api/v2/product/$code.json?fields=product_name,product_name_th,brands');
      final res = await http
          .get(uri, headers: {'User-Agent': 'ExpiryKeeper/1.0'})
          .timeout(const Duration(seconds: 6));
      if (res.statusCode != 200) return null;
      final j = jsonDecode(res.body) as Map<String, dynamic>;
      if (j['status'] != 1) return null;
      final p = j['product'] as Map<String, dynamic>;
      final name = (p['product_name_th'] ?? p['product_name'] ?? '').toString().trim();
      final brand = (p['brands'] ?? '').toString().split(',').first.trim();
      if (name.isEmpty) return null;
      return brand.isEmpty || name.contains(brand) ? name : '$brand $name';
    } catch (_) {
      return null; // ออฟไลน์ก็ไม่พัง
    }
  }
}
