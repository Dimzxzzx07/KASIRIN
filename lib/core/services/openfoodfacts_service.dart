import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

/// Barcode lookup fallback: Open Food Facts public API.
/// If the internal SQLite database does not know a barcode, KASIRIN asks OFF,
/// then caches name + image URL into the internal master data automatically.
class OpenFoodFactsService {
  static const String _base = 'https://world.openfoodfacts.org/api/v2/product';

  static Future<OffProduct?> lookup(String barcode) async {
    try {
      final http.Response resp = await http.get(
        Uri.parse('$_base/$barcode.json'),
        headers: const {'User-Agent': 'KASIRIN/1.0 (kasirin.app)'},
      ).timeout(const Duration(seconds: 15));
      if (resp.statusCode != 200) return null;
      final Map<String, dynamic> data = jsonDecode(resp.body) as Map<String, dynamic>;
      if (data['status'] != 1) return null;
      final Map<String, dynamic> p = (data['product'] ?? {}) as Map<String, dynamic>;
      final String name = ((p['product_name'] ??
              (p['product_name_id'] ?? p['product_name_en'] ?? '')) as String)
          .trim();
      if (name.isEmpty) return null;
      final String image = ((p['image_front_url'] ??
              p['image_url'] ??
              (p['image_front_small_url'] ?? '')) as String);
      final List<dynamic> cats = (p['categories_tags'] ?? []) as List<dynamic>;
      return OffProduct(
        barcode: barcode,
        name: name,
        imageUrl: image,
        category: cats.isNotEmpty
            ? cats.first.toString().split(':').last.replaceAll('-', ' ')
            : 'Lainnya',
      );
    } on SocketException {
      return null;
    } catch (_) {
      return null;
    }
  }
}

class OffProduct {
  final String barcode;
  final String name;
  final String imageUrl;
  final String category;
  const OffProduct(
      {required this.barcode, required this.name, required this.imageUrl,
      required this.category});
}
