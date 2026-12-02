import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../core/tema.dart';
import '../models/pesanan.dart';
import '../services/beli_lagi.dart';
import '../services/pesanan_service.dart';
import '../state/cart_state.dart';
import '../widgets/info_status.dart';
import '../widgets/status_chip.dart';
import 'pembayaran_qris_page.dart';
import 'pesanan_detail_page.dart';

class PesananSayaPage extends StatefulWidget {
  /// Dipanggil setelah "Beli lagi" berhasil, untuk membuka tab Keranjang.
  final VoidCallback? onKeranjang;
  const PesananSayaPage({super.key, this.onKeranjang});

  @override
  State<PesananSayaPage> createState() => _PesananSayaPageState();
}

class _PesananSayaPageState extends State<PesananSayaPage> {
  static const _filter = ['Semua', 'Berlangsung', 'Selesai', 'Dibatalkan'];

  final List<Pesanan> _items = [];
  int _halaman = 0;
  bool _adaLagi = false;
  bool _loading = false;
  String? _error;
  int _f = 0;
  int? _sibuk; // id pesanan yang sedang diproses "Beli lagi"

  @override
  void initState() {
    super.initState();
    _muat(reset: true);
  }

  Future<void> _muat({bool reset = false}) async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
      if (reset) {
        _items.clear();
        _halaman = 0;
        _adaLagi = false;
      }
    });
    try {
      final h = await PesananService.daftar(halaman: _halaman + 1);
      if (!mounted) return;
      setState(() {
        _items.addAll(h.items);
        _halaman = h.halaman;
        _adaLagi = h.adaLagi;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.detail);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// "Berlangsung" mencakup beberapa status, jadi disaring di aplikasi.
  List<Pesanan> get _tampil => _items.where((p) {
    switch (_f) {
      case 1:
        return !p.final_;
      case 2:
        return p.status == 'SELESAI';
      case 3:
        return p.status == 'DIBATALKAN';
      default:
        return true;
    }
  }).toList();

  void _pesan(String teks) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(teks)));
  }

  Future<void> _push(Widget halaman) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => halaman));
    // Status bisa berubah (dibayar/dibatalkan) selama di halaman lain.
    if (mounted) _muat(reset: true);
  }

  Future<void> _beliLagi(Pesanan p) async {
    setState(() => _sibuk = p.id);
    final hasil = await BeliLagi.jalankan(context.read<CartState>(), p.items);
    if (!mounted) return;
    setState(() => _sibuk = null);
    if (hasil.masuk == 0) {
      _pesan('Barang di pesanan ini sedang tidak tersedia.');
      return;
    }
    _pesan(
      hasil.dilewati == 0
          ? 'Barang ditambahkan ke keranjang.'
          : '${hasil.masuk} barang ditambahkan, ${hasil.dilewati} tidak tersedia.',
    );
    widget.onKeranjang?.call();
  }

  void _bantuan() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Butuh bantuan?'),
        content: const Text(
          'Hubungi apotek langsung untuk bantuan pesanan, terutama bila pesanan sudah diproses dan tidak bisa dibatalkan dari aplikasi.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Mengerti'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pesanan saya')),
      body: Column(
        children: [
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (var i = 0; i < _filter.length; i++)
                  _pil(_filter[i], _f == i, () => setState(() => _f = i)),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => _muat(reset: true),
              child: _isi(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pil(String label, bool aktif, VoidCallback onTap) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: Center(
      child: Material(
        color: aktif ? Warna.primerTua : Colors.white,
        shape: StadiumBorder(
          side: BorderSide(color: aktif ? Warna.primerTua : Warna.garis),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: aktif ? Colors.white : Warna.teksSamar,
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _isi() {
    if (_items.isEmpty && _loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_items.isEmpty && _error != null) {
      return ListView(
        children: [
          const SizedBox(height: 120),
          const Icon(Icons.cloud_off, size: 48, color: Warna.teksSamar),
          const SizedBox(height: 12),
          Center(child: Text(_error!, textAlign: TextAlign.center)),
          const SizedBox(height: 12),
          Center(
            child: FilledButton(
              onPressed: () => _muat(reset: true),
              child: const Text('Coba lagi'),
            ),
          ),
        ],
      );
    }

    final tampil = _tampil;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        if (tampil.isEmpty && !_loading)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 60),
            child: Center(
              child: Text(
                _items.isEmpty
                    ? 'Belum ada pesanan.'
                    : 'Tidak ada pesanan di kategori ini.',
                style: const TextStyle(color: Warna.teksSamar),
              ),
            ),
          ),
        for (final p in tampil)
          Padding(padding: const EdgeInsets.only(bottom: 12), child: _kartu(p)),
        _kaki(),
        if (_items.isNotEmpty) _kartuBantuan(),
      ],
    );
  }

  Widget _kaki() {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(8),
        child: Text(_error!, textAlign: TextAlign.center),
      );
    }
    if (_adaLagi) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Center(
          child: OutlinedButton(
            onPressed: () => _muat(),
            child: const Text('Muat lebih banyak'),
          ),
        ),
      );
    }
    return const SizedBox.shrink();
  }

  Widget _kartuBantuan() => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Material(
      color: Warna.mint,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: _bantuan,
        child: const Padding(
          padding: EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(Icons.help_outline, color: Warna.primerTua, size: 26),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Butuh bantuan?',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: Warna.primerTua,
                      ),
                    ),
                    Text(
                      'Kami siap membantu pesanan Anda.',
                      style: TextStyle(fontSize: 12.5, color: Warna.primerTua),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: Warna.primerTua),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _kartu(Pesanan p) {
    final nama1 = p.items.isEmpty ? 'Pesanan ${p.nomor}' : p.items.first.nama;
    String sub;
    if (p.items.length > 1) {
      final sisa = p.items.length - 2;
      sub =
          '+ ${p.items[1].nama}${sisa > 0 ? ' dan $sisa lainnya' : ''} · ${p.jumlahBarang} barang';
    } else {
      sub = '${p.jumlahBarang} barang · ${p.pemenuhanLabel}';
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _push(PesananDetailPage(id: p.id)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      p.nomor,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  StatusChip(status: p.status),
                ],
              ),
              if (p.waktuPesan != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    tanggalJam(p.waktuPesan!),
                    style: const TextStyle(
                      fontSize: 12,
                      color: Warna.teksSamar,
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: Warna.mint,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.inventory_2_outlined,
                      color: Warna.primer,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          nama1,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          sub,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Warna.teksSamar,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (!p.final_) ...[const SizedBox(height: 12), _banner(p)],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      rupiah(p.total),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: Warna.primerTua,
                      ),
                    ),
                  ),
                  _aksi(p),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _banner(Pesanan p) {
    final i = infoPesanan(p);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: i.latar,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(i.ikon, color: i.isi, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  i.judul,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: i.isi,
                  ),
                ),
                if (i.sub.isNotEmpty)
                  Text(i.sub, style: TextStyle(fontSize: 11.5, color: i.isi)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _aksi(Pesanan p) {
    final gaya = FilledButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
    );
    if (p.perluBayarQris) {
      return FilledButton(
        style: gaya,
        onPressed: () => _push(PembayaranQrisPage(pesananId: p.id)),
        child: const Text('Bayar sekarang'),
      );
    }
    if (!p.final_) {
      return FilledButton(
        style: gaya,
        onPressed: () => _push(PesananDetailPage(id: p.id)),
        child: const Text('Lacak pesanan'),
      );
    }
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      ),
      onPressed: _sibuk != null ? null : () => _beliLagi(p),
      child: _sibuk == p.id
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Text('Beli lagi'),
    );
  }
}
