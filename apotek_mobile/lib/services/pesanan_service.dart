import '../core/api_client.dart';
import '../models/pesanan.dart';
import '../state/cart_state.dart';

class HalamanPesanan {
  final List<Pesanan> items;
  final int halaman;
  final bool adaLagi;
  HalamanPesanan(this.items, this.halaman, this.adaLagi);
}

class HasilValidasi {
  final bool valid;
  final double ongkirAntar;
  final String? masalah;
  HasilValidasi({
    required this.valid,
    required this.ongkirAntar,
    this.masalah,
  });
}

class PesananService {
  static List<Map<String, int>> _items(List<CartItem> items) => [
        for (final i in items) {'produk_id': i.produkId, 'jumlah': i.jumlah},
      ];

  /// Memeriksa stok dan mengambil besar ongkir antar dari server.
  /// Catatan: stok kurang dibalas 200 dengan valid=false, bukan error.
  static Future<HasilValidasi> validasi(List<CartItem> items) async {
    final res = await ApiClient.instance
        .post('/keranjang/validasi', body: {'items': _items(items)});
    final m = res is Map ? res : const {};

    String? masalah;
    final baris = m['items'];
    if (baris is List) {
      final buruk = baris
          .whereType<Map>()
          .where((b) => b['cukup'] == false)
          .toList();
      if (buruk.isNotEmpty) {
        final b = buruk.first;
        masalah =
            'Stok ${b['nama_produk'] ?? 'produk'} tidak mencukupi (tersedia ${b['stok_tersedia'] ?? 0}).';
      }
    }

    return HasilValidasi(
      valid: m['valid'] != false && masalah == null,
      ongkirAntar: double.tryParse('${m['ongkir_antar'] ?? 0}') ?? 0,
      masalah: masalah,
    );
  }

  static Future<Map<String, dynamic>> buat({
    required List<CartItem> items,
    required String pemenuhan,
    required String pembayaran,
    String? alamat,
  }) async {
    final res = await ApiClient.instance.post('/pesanan', body: {
      'metode_pemenuhan': pemenuhan,
      'metode_pembayaran': pembayaran,
      if (pemenuhan == 'ANTAR') 'alamat_pengiriman': alamat,
      'items': _items(items),
    });
    return res is Map ? Map<String, dynamic>.from(res) : <String, dynamic>{};
  }

  static Future<HalamanPesanan> daftar({int halaman = 1, String? status}) async {
    final data = await ApiClient.instance.get('/pesanan', query: {
      'page': halaman,
      if (status != null) 'status': status,
    });
    final List raw = data is List ? data : (data['data'] as List? ?? []);
    var terakhir = halaman;
    if (data is Map && data['last_page'] is num) {
      terakhir = (data['last_page'] as num).toInt();
    }
    return HalamanPesanan(
      raw
          .whereType<Map>()
          .map((e) => Pesanan.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      halaman,
      halaman < terakhir,
    );
  }

  static Future<Pesanan> detail(int id) async {
    final res = await ApiClient.instance.get('/pesanan/$id');
    var m = Map<String, dynamic>.from(res as Map);
    if (m['data'] is Map && m['id'] == null) {
      m = Map<String, dynamic>.from(m['data'] as Map);
    }
    return Pesanan.fromJson(m);
  }

  static Future<void> batal(int id) async {
    await ApiClient.instance.post('/pesanan/$id/batal');
  }

  /// Hanya berfungsi di backend mode local.
  static Future<void> simulasiBayar(int id) async {
    await ApiClient.instance.post('/pesanan/$id/simulasi-bayar');
  }
}