import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../core/tema.dart';
import '../services/pesanan_service.dart';
import '../state/cart_state.dart';
import '../widgets/kemasan_produk.dart';
import 'checkout_page.dart';

class KeranjangPage extends StatefulWidget {
  /// Dipanggil tombol "Mulai belanja" saat keranjang kosong.
  final VoidCallback? onBelanja;
  const KeranjangPage({super.key, this.onBelanja});

  @override
  State<KeranjangPage> createState() => _KeranjangPageState();
}

class _KeranjangPageState extends State<KeranjangPage> {
  bool _loading = false;

  void _pesan(String teks) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(teks)));
  }

  Future<void> _lanjut() async {
    final cart = context.read<CartState>();
    setState(() => _loading = true);
    try {
      final hasil = await PesananService.validasi(cart.items);
      if (!mounted) return;
      if (!hasil.valid) {
        _pesan(hasil.masalah ?? 'Stok tidak mencukupi.');
        return;
      }
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => CheckoutPage(ongkirAntar: hasil.ongkirAntar),
        ),
      );
    } on ApiException catch (e) {
      if (mounted) _pesan(e.detail);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartState>();
    final items = cart.items;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          items.isEmpty ? 'Keranjang' : 'Keranjang (${cart.jumlahJenis})',
        ),
      ),
      body: items.isEmpty ? _kosong() : _isi(cart, items),
      bottomNavigationBar: items.isEmpty
          ? null
          : Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Warna.garis)),
              ),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _loading ? null : _lanjut,
                  child: _loading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Lanjut ke pemesanan'),
                ),
              ),
            ),
    );
  }

  Widget _kosong() => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.shopping_cart_outlined,
            size: 64,
            color: Color(0xFFB6C2BF),
          ),
          const SizedBox(height: 16),
          const Text(
            'Keranjangmu masih kosong',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          const Text(
            'Yuk, pilih obat dan kebutuhan kesehatanmu.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: Warna.teksSamar),
          ),
          if (widget.onBelanja != null) ...[
            const SizedBox(height: 20),
            FilledButton(
              onPressed: widget.onBelanja,
              child: const Text('Mulai belanja'),
            ),
          ],
        ],
      ),
    ),
  );

  Widget _isi(CartState cart, List<CartItem> items) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            '${cart.jumlahJenis} jenis produk',
            style: const TextStyle(fontSize: 13, color: Warna.teksSamar),
          ),
        ),
        for (final it in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _KartuItem(
              item: it,
              onKurang: () => cart.ubah(it.produkId, -1),
              onTambah: () {
                if (!cart.ubah(it.produkId, 1)) {
                  _pesan('Stok ${it.nama} tidak cukup.');
                }
              },
              onHapus: () => cart.hapus(it.produkId),
            ),
          ),
        Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _pesan('Kode promo belum tersedia.'),
            child: const Padding(
              padding: EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(Icons.confirmation_number_outlined, color: Warna.primer),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Punya kode promo?',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  Icon(Icons.chevron_right, color: Warna.teksSamar),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Subtotal (${cart.jumlahTotal} barang)',
                        style: const TextStyle(
                          fontSize: 13,
                          color: Warna.teksSamar,
                        ),
                      ),
                    ),
                    Text(
                      rupiah(cart.total),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const Divider(height: 24, color: Warna.garis),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Total sementara',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Text(
                      rupiah(cart.total),
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Warna.primerTua,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _KartuItem extends StatelessWidget {
  final CartItem item;
  final VoidCallback onKurang;
  final VoidCallback onTambah;
  final VoidCallback onHapus;

  const _KartuItem({
    required this.item,
    required this.onKurang,
    required this.onTambah,
    required this.onHapus,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 68,
                  child: KemasanProduk(
                    nama: item.nama,
                    seed: item.kategoriId ?? item.produkId,
                    tinggi: 68,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.nama,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '1 ${item.satuan}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Warna.teksSamar,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        rupiah(item.harga),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: Warna.primerTua,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: Warna.teksSamar,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                  ),
                  onPressed: onHapus,
                  icon: const Icon(Icons.delete_outline, size: 20),
                  label: const Text('Hapus'),
                ),
                const Spacer(),
                Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: Warna.garis),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.remove, size: 20),
                        onPressed: item.jumlah > 1 ? onKurang : null,
                      ),
                      SizedBox(
                        width: 28,
                        child: Text(
                          '${item.jumlah}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.add, size: 20),
                        onPressed: onTambah,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
