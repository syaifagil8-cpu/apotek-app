import '../core/api_client.dart';
import '../models/kategori.dart';
import '../models/produk.dart';

class HalamanProduk {
  final List<Produk> items;
  final int halaman;
  final int halamanTerakhir;

  HalamanProduk(this.items, this.halaman, this.halamanTerakhir);

  bool get adaLagi => halaman < halamanTerakhir;
}

class ProdukService {
  static Future<List<Kategori>> kategori() async {
    final data = await ApiClient.instance.get('/kategori');
    final list = data is List ? data : (data['data'] as List? ?? []);
    return list
        .map((e) => Kategori.fromJson(e as Map<String, dynamic>))
        .where((k) => k.aktif)
        .toList();
  }

  static Future<HalamanProduk> ambil({
    int halaman = 1,
    String? cari,
    int? kategoriId,
  }) async {
    final data = await ApiClient.instance.get('/produk', query: {
      'page': halaman,
      // Nama parameter pencarian belum kuketahui pasti; kirim beberapa.
      // Yang tidak dikenal Laravel akan diabaikan.
      if (cari != null && cari.isNotEmpty) 'search': cari,
      if (cari != null && cari.isNotEmpty) 'q': cari,
      if (kategoriId != null) 'kategori_id': kategoriId,
    });

    final List raw;
    int terakhir = halaman;
    if (data is List) {
      raw = data;
    } else {
      raw = data['data'] as List? ?? [];
      if (data['last_page'] is num) {
        terakhir = (data['last_page'] as num).toInt();
      } else if (data['next_page_url'] != null) {
        terakhir = halaman + 1;
      }
    }

    final items = raw
        .map((e) => Produk.fromJson(e as Map<String, dynamic>))
        .toList();
    return HalamanProduk(items, halaman, terakhir);
  }

  static Future<Produk> detail(int id) async {
    final data = await ApiClient.instance.get('/produk/$id');
    var m = Map<String, dynamic>.from(data as Map);
    if (m['data'] is Map && m['id'] == null) {
      m = Map<String, dynamic>.from(m['data'] as Map);
    }
    return Produk.fromJson(m);
  }
}