double _d(dynamic v) =>
    v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;
int _i(dynamic v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
DateTime? _t(dynamic v) =>
    v == null ? null : DateTime.tryParse('$v')?.toLocal();

/// Relasi bisa datang sebagai objek atau daftar berisi satu objek.
Map<String, dynamic>? _map(dynamic v) {
  if (v is Map) return Map<String, dynamic>.from(v);
  if (v is List && v.isNotEmpty && v.first is Map) {
    return Map<String, dynamic>.from(v.first as Map);
  }
  return null;
}

String rapikan(String s) => s.isEmpty
    ? '-'
    : s
          .split('_')
          .map(
            (w) => w.isEmpty
                ? w
                : w[0].toUpperCase() + w.substring(1).toLowerCase(),
          )
          .join(' ');

class ItemPesanan {
  final int produkId;
  final String nama;
  final String satuan;
  final int jumlah;
  final double hargaSatuan;
  final double subtotal;

  ItemPesanan({
    required this.produkId,
    required this.nama,
    required this.satuan,
    required this.jumlah,
    required this.hargaSatuan,
    required this.subtotal,
  });

  factory ItemPesanan.fromJson(Map<String, dynamic> j) {
    final p = _map(j['produk']);
    return ItemPesanan(
      produkId: _i(j['produk_id'] ?? p?['id']),
      nama: '${p?['nama_produk'] ?? 'Produk #${j['produk_id'] ?? ''}'}',
      satuan: '${p?['satuan'] ?? ''}',
      jumlah: _i(j['jumlah']),
      hargaSatuan: _d(j['harga_satuan']),
      subtotal: _d(j['subtotal']),
    );
  }
}

class Bayar {
  final String metode;
  final String status;
  final String? referensi;

  Bayar({required this.metode, required this.status, required this.referensi});

  /// Nilai enum sukses belum kuketahui pasti, jadi beberapa kemungkinan dicek.
  bool get lunas =>
      const {'BERHASIL', 'LUNAS', 'DIBAYAR', 'SUKSES'}.contains(status);

  String get label {
    if (lunas) return 'Lunas';
    switch (status) {
      case 'MENUNGGU':
        return 'Menunggu pembayaran';
      case 'GAGAL':
        return 'Gagal';
      case 'DIBATALKAN':
        return 'Dibatalkan';
      default:
        return rapikan(status);
    }
  }

  factory Bayar.fromJson(Map<String, dynamic> j) => Bayar(
    metode: '${j['metode'] ?? ''}',
    status: '${j['status_pembayaran'] ?? ''}',
    referensi: j['referensi_pembayaran'] as String?,
  );
}

class Kirim {
  final String status;
  final String? kurir;
  final String? telepon;
  final DateTime? waktuSampai;

  Kirim({required this.status, this.kurir, this.telepon, this.waktuSampai});

  factory Kirim.fromJson(Map<String, dynamic> j) {
    final k = _map(j['karyawan']);
    return Kirim(
      status: '${j['status_pengiriman'] ?? ''}',
      kurir: k?['nama'] as String?,
      telepon: k?['no_telepon'] as String?,
      waktuSampai: _t(j['waktu_sampai']),
    );
  }
}

class Pesanan {
  final int id;
  final String nomor;
  final String pemenuhan;
  final String metodeBayar;
  final String? alamat;
  final double total;
  final double ongkir;
  final String status;
  final DateTime? waktuPesan;
  final DateTime? waktuSelesai;
  final DateTime? kedaluwarsa;
  final List<ItemPesanan> items;
  final Bayar? bayar;
  final Kirim? kirim;

  Pesanan({
    required this.id,
    required this.nomor,
    required this.pemenuhan,
    required this.metodeBayar,
    required this.alamat,
    required this.total,
    required this.ongkir,
    required this.status,
    required this.waktuPesan,
    required this.waktuSelesai,
    required this.kedaluwarsa,
    required this.items,
    required this.bayar,
    required this.kirim,
  });

  bool get lunas => bayar?.lunas ?? false;
  bool get final_ => status == 'SELESAI' || status == 'DIBATALKAN';
  bool get bisaDibatalkan => status == 'MENUNGGU_KONFIRMASI' && !lunas;
  bool get perluBayarQris => metodeBayar == 'QRIS' && !lunas && !final_;
  bool get antar => pemenuhan == 'ANTAR';

  double get subtotal => total - ongkir;
  int get jumlahBarang => items.fold(0, (s, e) => s + e.jumlah);
  String get pemenuhanLabel => antar ? 'Diantar' : 'Ambil di apotek';

  factory Pesanan.fromJson(Map<String, dynamic> j) {
    final detail = j['detail'];
    final kirim = _map(j['pengiriman']);
    final bayar = _map(j['pembayaran']);
    return Pesanan(
      id: _i(j['id']),
      nomor: '${j['nomor_pesanan'] ?? '#${j['id']}'}',
      pemenuhan: '${j['metode_pemenuhan'] ?? ''}',
      metodeBayar: '${j['metode_pembayaran'] ?? ''}',
      alamat: j['alamat_pengiriman'] as String?,
      total: _d(j['total']),
      ongkir: _d(j['ongkir']),
      status: '${j['status_pesanan'] ?? ''}',
      waktuPesan: _t(j['waktu_pesan'] ?? j['created_at']),
      waktuSelesai: _t(j['waktu_selesai']),
      kedaluwarsa: _t(j['reservasi_kedaluwarsa_at']),
      items: detail is List
          ? detail
                .whereType<Map>()
                .map((e) => ItemPesanan.fromJson(Map<String, dynamic>.from(e)))
                .toList()
          : [],
      bayar: bayar == null ? null : Bayar.fromJson(bayar),
      kirim: kirim == null ? null : Kirim.fromJson(kirim),
    );
  }
}
