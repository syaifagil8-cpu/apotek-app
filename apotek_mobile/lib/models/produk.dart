double _toDouble(dynamic v) =>
    v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;

int _toInt(dynamic v) =>
    v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;

class Produk {
  final int id;
  final int? kategoriId;
  final String kode;
  final String nama;
  final String? deskripsi;
  final double harga;
  final int stokTersedia;
  final String satuan;
  final String? namaKategori;

  Produk({
    required this.id,
    required this.kategoriId,
    required this.kode,
    required this.nama,
    required this.deskripsi,
    required this.harga,
    required this.stokTersedia,
    required this.satuan,
    required this.namaKategori,
  });

  bool get habis => stokTersedia <= 0;

  factory Produk.fromJson(Map<String, dynamic> j) {
    final kat = j['kategori'];
    return Produk(
      id: _toInt(j['id']),
      kategoriId: j['kategori_id'] == null ? null : _toInt(j['kategori_id']),
      kode: '${j['kode_produk'] ?? ''}',
      nama: '${j['nama_produk'] ?? ''}',
      deskripsi: j['deskripsi'] as String?,
      // harga datang sebagai string, mis. "5000.00"
      harga: _toDouble(j['harga']),
      // stok_tersedia = stok - stok_reservasi (dihitung backend)
      stokTersedia: _toInt(j['stok_tersedia'] ?? j['stok']),
      satuan: '${j['satuan'] ?? ''}',
      namaKategori: kat is Map ? kat['nama_kategori'] as String? : null,
    );
  }
}