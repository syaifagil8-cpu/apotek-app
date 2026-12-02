import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/produk.dart';

class CartItem {
  final int produkId;
  final int? kategoriId;
  final String nama;
  final String satuan;
  final double harga;
  int jumlah;
  int stokMaks;

  CartItem({
    required this.produkId,
    this.kategoriId,
    required this.nama,
    required this.satuan,
    required this.harga,
    required this.jumlah,
    required this.stokMaks,
  });

  double get subtotal => harga * jumlah;

  Map<String, dynamic> toJson() => {
    'produk_id': produkId,
    'kategori_id': kategoriId,
    'nama': nama,
    'satuan': satuan,
    'harga': harga,
    'jumlah': jumlah,
    'stok_maks': stokMaks,
  };

  factory CartItem.fromJson(Map<String, dynamic> j) => CartItem(
    produkId: (j['produk_id'] as num).toInt(),
    kategoriId: (j['kategori_id'] as num?)?.toInt(),
    nama: '${j['nama']}',
    satuan: '${j['satuan']}',
    harga: (j['harga'] as num).toDouble(),
    jumlah: (j['jumlah'] as num).toInt(),
    stokMaks: (j['stok_maks'] as num).toInt(),
  );
}

class CartState extends ChangeNotifier {
  int? _userId;
  final Map<int, CartItem> _items = {};

  List<CartItem> get items => _items.values.toList();
  bool get kosong => _items.isEmpty;
  int get jumlahJenis => _items.length;
  int get jumlahTotal => _items.values.fold(0, (s, i) => s + i.jumlah);
  double get total => _items.values.fold(0.0, (s, i) => s + i.subtotal);

  String get _key => 'keranjang_$_userId';

  /// Dipanggil dari ProxyProvider saat akun berganti. Tidak boleh memanggil
  /// notifyListeners secara sinkron karena berjalan di tahap build.
  void sinkron(int? userId) {
    if (_userId == userId) return;
    _userId = userId;
    _items.clear();
    if (userId != null) Future.microtask(_muat);
  }

  Future<void> _muat() async {
    final uid = _userId;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('keranjang_$uid');
    if (uid != _userId) return; // akun sudah berganti selama memuat
    if (raw != null) {
      try {
        final list = jsonDecode(raw) as List;
        for (final e in list) {
          final it = CartItem.fromJson(e as Map<String, dynamic>);
          _items[it.produkId] = it;
        }
      } catch (_) {
        // Data rusak: abaikan, mulai dari keranjang kosong.
      }
    }
    notifyListeners();
  }

  Future<void> _simpan() async {
    if (_userId == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode(_items.values.map((e) => e.toJson()).toList()),
    );
  }

  int jumlahDi(int produkId) => _items[produkId]?.jumlah ?? 0;

  /// Mengembalikan false kalau melebihi stok yang tersedia.
  bool tambah(Produk p, {int jumlah = 1}) {
    final ada = _items[p.id];
    final baru = (ada?.jumlah ?? 0) + jumlah;
    if (baru > p.stokTersedia) return false;
    if (ada == null) {
      _items[p.id] = CartItem(
        produkId: p.id,
        kategoriId: p.kategoriId,
        nama: p.nama,
        satuan: p.satuan,
        harga: p.harga,
        jumlah: baru,
        stokMaks: p.stokTersedia,
      );
    } else {
      ada.jumlah = baru;
      ada.stokMaks = p.stokTersedia;
    }
    _simpan();
    notifyListeners();
    return true;
  }

  /// delta +1 / -1. Jumlah 0 menghapus item. False kalau melebihi stok.
  bool ubah(int produkId, int delta) {
    final it = _items[produkId];
    if (it == null) return false;
    final baru = it.jumlah + delta;
    if (baru <= 0) {
      _items.remove(produkId);
    } else if (baru > it.stokMaks) {
      return false;
    } else {
      it.jumlah = baru;
    }
    _simpan();
    notifyListeners();
    return true;
  }

  void hapus(int produkId) {
    _items.remove(produkId);
    _simpan();
    notifyListeners();
  }

  void kosongkan() {
    _items.clear();
    _simpan();
    notifyListeners();
  }
}
