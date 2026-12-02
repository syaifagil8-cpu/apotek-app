import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../core/tema.dart';
import '../models/produk.dart';
import '../state/cart_state.dart';
import '../widgets/kemasan_produk.dart';
import '../widgets/perlu_masuk.dart';

class ProdukDetailPage extends StatefulWidget {
  final Produk produk;
  const ProdukDetailPage({super.key, required this.produk});

  @override
  State<ProdukDetailPage> createState() => _ProdukDetailPageState();
}

class _ProdukDetailPageState extends State<ProdukDetailPage> {
  int _jumlah = 1;

  /// Jumlah yang masih boleh ditambah = stok tersedia - yang sudah di keranjang.
  int _maks(CartState cart) {
    final sisa = widget.produk.stokTersedia - cart.jumlahDi(widget.produk.id);
    return sisa < 0 ? 0 : sisa;
  }

  int _jumlahEfektif(int maks) => maks == 0 ? 0 : _jumlah.clamp(1, maks);

  Future<void> _tambah() async {
    if (!await pastikanMasuk(context)) return;
    if (!mounted) return;

    final cart = context.read<CartState>();
    final jumlah = _jumlahEfektif(_maks(cart));
    if (jumlah < 1) return;

    final p = widget.produk;
    final ok = cart.tambah(p, jumlah: jumlah);
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          content: Text(
            ok
                ? '$jumlah ${p.nama} masuk keranjang'
                : 'Stok ${p.nama} tidak cukup',
          ),
        ),
      );
    if (ok) Navigator.of(context).pop();
  }

  void _favorit() {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('Fitur favorit belum tersedia.')),
      );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.produk;
    final cart = context.watch<CartState>();
    final maks = _maks(cart);
    final jumlah = _jumlahEfektif(maks);
    final sisaSedikit = !p.habis && p.stokTersedia <= 5;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail produk'),
        actions: [
          IconButton(
            tooltip: 'Favorit',
            icon: const Icon(Icons.favorite_border),
            onPressed: _favorit,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          KemasanProduk(nama: p.nama, seed: p.kategoriId ?? p.id, tinggi: 190),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (p.namaKategori != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Warna.mint,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    p.namaKategori!,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Warna.primerTua,
                    ),
                  ),
                ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.circle,
                    size: 9,
                    color: p.habis ? Colors.red : Warna.primerTua,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    p.habis ? 'Habis' : 'Tersedia',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: p.habis ? Colors.red : Warna.primerTua,
                    ),
                  ),
                ],
              ),
              if (sisaSedikit)
                Text(
                  'Sisa ${p.stokTersedia}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.orange.shade800,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            p.nama,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '1 ${p.satuan}',
            style: const TextStyle(fontSize: 13, color: Warna.teksSamar),
          ),
          const SizedBox(height: 8),
          Text(
            rupiah(p.harga),
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: Warna.primerTua,
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Deskripsi',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: Warna.primerTua,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    (p.deskripsi != null && p.deskripsi!.isNotEmpty)
                        ? p.deskripsi!
                        : 'Belum ada deskripsi untuk produk ini.',
                    style: const TextStyle(
                      fontSize: 13.5,
                      height: 1.5,
                      color: Warna.teksSamar,
                    ),
                  ),
                  const Divider(height: 28, color: Warna.garis),
                  _baris('Kode produk', p.kode),
                  _baris('Satuan', p.satuan),
                  _baris('Stok tersedia', '${p.stokTersedia}'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Warna.peringatanLatar,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFFDE68A)),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.error_outline,
                  size: 20,
                  color: Warna.peringatanTeks,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Baca aturan pakai. Bila keluhan berlanjut, hubungi dokter.',
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.4,
                      color: Warna.peringatanTeks,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Warna.garis)),
        ),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              Container(
                decoration: BoxDecoration(
                  border: Border.all(color: Warna.garis),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.remove),
                      onPressed: jumlah > 1
                          ? () => setState(() => _jumlah = jumlah - 1)
                          : null,
                    ),
                    SizedBox(
                      width: 28,
                      child: Text(
                        '$jumlah',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.add),
                      onPressed: jumlah < maks
                          ? () => setState(() => _jumlah = jumlah + 1)
                          : null,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: maks == 0 ? null : _tambah,
                  child: Text(
                    p.habis
                        ? 'Stok habis'
                        : (maks == 0
                              ? 'Sudah maksimal di keranjang'
                              : 'Tambah keranjang'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _baris(String label, String nilai) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 13, color: Warna.teksSamar),
          ),
        ),
        Text(
          nilai,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );
}
