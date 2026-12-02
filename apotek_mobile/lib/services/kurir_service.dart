import '../core/api_client.dart';
import '../models/tugas.dart';

class HalamanTugas {
  final List<Tugas> items;
  final int halaman;
  final bool adaLagi;
  HalamanTugas(this.items, this.halaman, this.adaLagi);
}

class KurirService {
  static List<Tugas> _daftar(dynamic data) {
    final List raw = data is List
        ? data
        : (data is Map ? (data['data'] as List? ?? []) : []);
    return raw
        .whereType<Map>()
        .map((e) => Tugas.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  static Future<List<Tugas>> saya() async =>
      _daftar(await ApiClient.instance.get('/pengiriman/saya'));

  static Future<HalamanTugas> riwayat({int halaman = 1}) async {
    final data = await ApiClient.instance
        .get('/pengiriman/riwayat', query: {'page': halaman});
    var terakhir = halaman;
    if (data is Map && data['last_page'] is num) {
      terakhir = (data['last_page'] as num).toInt();
    }
    return HalamanTugas(_daftar(data), halaman, halaman < terakhir);
  }

  /// status: DALAM_PENGIRIMAN | TERKIRIM | GAGAL
  static Future<void> ubahStatus(int id, String status) async {
    await ApiClient.instance
        .patch('/pengiriman/$id/status', body: {'status': status});
  }

  static Future<void> terimaTunai(int id, double jumlah) async {
    await ApiClient.instance
        .post('/pengiriman/$id/terima-tunai', body: {'jumlah_diterima': jumlah});
  }
}