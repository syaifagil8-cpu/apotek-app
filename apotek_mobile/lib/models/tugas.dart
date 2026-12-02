import 'pesanan.dart';

Map<String, dynamic>? _m(dynamic v) {
  if (v is Map) return Map<String, dynamic>.from(v);
  if (v is List && v.isNotEmpty && v.first is Map) {
    return Map<String, dynamic>.from(v.first as Map);
  }
  return null;
}

double _dd(dynamic v) =>
    v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;
int _ii(dynamic v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;

class Tugas {
  final int id; // id pengiriman
  final int pesananId;
  final String status; // status pengiriman
  final String? alamat;
  final DateTime? waktuSampai;
  final String nomor;
  final double total;
  final double ongkir;
  final String metodeBayar;
  final String statusPesanan;
  final String? pelanggan;
  final String? telepon;
  final List<ItemPesanan> items;
  final Bayar? bayar;

  Tugas({
    required this.id,
    required this.pesananId,
    required this.status,
    required this.alamat,
    required this.waktuSampai,
    required this.nomor,
    required this.total,
    required this.ongkir,
    required this.metodeBayar,
    required this.statusPesanan,
    required this.pelanggan,
    required this.telepon,
    required this.items,
    required this.bayar,
  });

  bool get lunas => bayar?.lunas ?? false;

  double get subtotal => total - ongkir;

  /// Kurir masih harus menagih uang tunai.
  bool get perluTagihTunai => metodeBayar == 'TUNAI' && !lunas;

  factory Tugas.fromJson(Map<String, dynamic> j) {
    final p = _m(j['pesanan']);
    final u = _m(p?['user']);
    final b = _m(p?['pembayaran']);
    final detail = p?['detail'];
    return Tugas(
      id: _ii(j['id']),
      pesananId: _ii(j['pesanan_id'] ?? p?['id']),
      status: '${j['status_pengiriman'] ?? ''}',
      alamat: j['alamat_pengiriman'] as String?,
      waktuSampai: j['waktu_sampai'] == null
          ? null
          : DateTime.tryParse('${j['waktu_sampai']}')?.toLocal(),
      nomor: '${p?['nomor_pesanan'] ?? '#${j['pesanan_id'] ?? ''}'}',
      total: _dd(p?['total']),
      ongkir: _dd(p?['ongkir']),
      metodeBayar: '${p?['metode_pembayaran'] ?? b?['metode'] ?? ''}',
      statusPesanan: '${p?['status_pesanan'] ?? ''}',
      pelanggan: u?['nama'] as String?,
      telepon: u?['no_telepon'] as String?,
      items: detail is List
          ? detail
                .whereType<Map>()
                .map((e) => ItemPesanan.fromJson(Map<String, dynamic>.from(e)))
                .toList()
          : [],
      bayar: b == null ? null : Bayar.fromJson(b),
    );
  }
}
