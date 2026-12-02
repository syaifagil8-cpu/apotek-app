import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../core/tema.dart';
import '../models/kategori.dart';
import '../models/produk.dart';
import '../services/produk_service.dart';
import '../state/auth_state.dart';
import '../state/cart_state.dart';
import '../widgets/kemasan_produk.dart';
import '../widgets/perlu_masuk.dart';
import 'produk_detail_page.dart';

class BerandaPage extends StatefulWidget {
  final VoidCallback onBukaProfil;
  const BerandaPage({super.key, required this.onBukaProfil});

  @override
  State<BerandaPage> createState() => _BerandaPageState();
}

class _BerandaPageState extends State<BerandaPage> {
  final _cariCtrl = TextEditingController();
  Timer? _debounce;

  List<Kategori> _kategori = [];
  final List<Produk> _items = [];
  int _halaman = 0;
  bool _adaLagi = false;
  bool _loading = false;
  String? _error;

  String _cari = '';
  int? _kategoriId;

  bool get _filterAktif => _cari.isNotEmpty || _kategoriId != null;

  @override
  void initState() {
    super.initState();
    _muatKategori();
    _muat(reset: true);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _cariCtrl.dispose();
    super.dispose();
  }

  Future<void> _muatKategori() async {
    try {
      final k = await ProdukService.kategori();
      if (mounted) setState(() => _kategori = k);
    } on ApiException {
      // Filter kategori opsional; abaikan kalau gagal.
    }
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
      final hal = await ProdukService.ambil(
        halaman: _halaman + 1,
        cari: _cari,
        kategoriId: _kategoriId,
      );
      if (!mounted) return;
      setState(() {
        _items.addAll(hal.items);
        _halaman = hal.halaman;
        _adaLagi = hal.adaLagi;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.detail);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Penyaringan di sisi aplikasi sebagai pengaman, kalau API mengabaikan
  /// parameter pencarian atau kategori.
  List<Produk> get _tampil {
    final q = _cari.toLowerCase();
    return _items.where((p) {
      if (_kategoriId != null && p.kategoriId != _kategoriId) return false;
      if (q.isNotEmpty &&
          !p.nama.toLowerCase().contains(q) &&
          !p.kode.toLowerCase().contains(q)) {
        return false;
      }
      return true;
    }).toList();
  }

  void _onCari(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      _cari = v.trim();
      _muat(reset: true);
    });
  }

  void _pilihKategori(int? id) {
    if (_kategoriId == id) return;
    _kategoriId = id;
    _muat(reset: true);
  }

  void _lihatSemua() {
    _cariCtrl.clear();
    _cari = '';
    _kategoriId = null;
    _muat(reset: true);
  }

  void _pesan(String teks) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(duration: const Duration(seconds: 1), content: Text(teks)),
      );
  }

  Future<void> _tambah(Produk p) async {
    if (!await pastikanMasuk(context)) return;
    if (!mounted) return;
    final ok = context.read<CartState>().tambah(p);
    _pesan(ok ? '${p.nama} masuk keranjang' : 'Stok ${p.nama} tidak cukup');
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();
    final tampil = _tampil;

    return Scaffold(
      backgroundColor: Warna.latar,
      body: RefreshIndicator(
        onRefresh: () => _muat(reset: true),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(child: _kepala(auth)),
            SliverToBoxAdapter(child: _lokasi(auth)),
            SliverToBoxAdapter(child: _pencarian()),
            SliverToBoxAdapter(child: _chipKategori()),
            SliverToBoxAdapter(child: _judulSeksi()),
            ..._isi(tampil),
          ],
        ),
      ),
    );
  }

  Widget _kepala(AuthState auth) {
    final nama = auth.user?.nama.trim().split(' ').first;
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(20, 0, 8, 14),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Halo, ${(nama == null || nama.isEmpty) ? 'Tamu' : nama} 👋',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Sehat lebih mudah, setiap hari.',
                      style: TextStyle(fontSize: 13, color: Warna.teksSamar),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Notifikasi',
                icon: const Icon(Icons.notifications_none_rounded, size: 26),
                onPressed: () => _pesan('Belum ada notifikasi.'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _lokasi(AuthState auth) {
    final alamat = auth.user?.alamat;
    final tamu = !auth.sudahMasuk;
    final teks = tamu
        ? 'Masuk untuk mulai memesan'
        : (alamat != null ? 'Diantar ke $alamat' : 'Atur alamat pengiriman');

    return InkWell(
      onTap: tamu ? () => auth.akhiriTamu() : widget.onBukaProfil,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
        child: Row(
          children: [
            Icon(
              tamu ? Icons.login : Icons.location_on_outlined,
              color: Warna.primer,
              size: 20,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                teks,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Warna.primerTua,
                ),
              ),
            ),
            const Icon(Icons.keyboard_arrow_down, color: Warna.primerTua),
          ],
        ),
      ),
    );
  }

  Widget _pencarian() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
    child: TextField(
      controller: _cariCtrl,
      onChanged: _onCari,
      decoration: const InputDecoration(
        hintText: 'Cari obat atau produk kesehatan',
        prefixIcon: Icon(Icons.search, color: Warna.teksSamar),
      ),
    ),
  );

  Widget _chipKategori() => SizedBox(
    height: 44,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      children: [
        _pil('Semua', _kategoriId == null, () => _pilihKategori(null)),
        for (final k in _kategori)
          _pil(k.nama, _kategoriId == k.id, () => _pilihKategori(k.id)),
      ],
    ),
  );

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

  Widget _judulSeksi() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
    child: Row(
      children: [
        const Expanded(
          child: Text(
            'Pilihan untuk Anda',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
        ),
        if (_filterAktif)
          TextButton(onPressed: _lihatSemua, child: const Text('Lihat semua')),
      ],
    ),
  );

  List<Widget> _isi(List<Produk> tampil) {
    if (_items.isEmpty && _loading) {
      return const [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }
    if (_items.isEmpty && _error != null) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.cloud_off, size: 48, color: Warna.teksSamar),
                const SizedBox(height: 12),
                Text(_error!, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => _muat(reset: true),
                  child: const Text('Coba lagi'),
                ),
              ],
            ),
          ),
        ),
      ];
    }
    if (tampil.isEmpty) {
      return const [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: Text('Produk tidak ditemukan.')),
        ),
      ];
    }

    return [
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverGrid(
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 240,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            mainAxisExtent: 248,
          ),
          delegate: SliverChildBuilderDelegate(
                        (_, i) => _KartuProduk(
              produk: tampil[i],
              onTambah: () => _tambah(tampil[i]),
              onBuka: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ProdukDetailPage(produk: tampil[i]),
                ),
              ),
            ),
            childCount: tampil.length,
          ),
        ),
      ),
      SliverToBoxAdapter(child: _kaki()),
    ];
  }

  Widget _kaki() {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(20),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Text(_error!, textAlign: TextAlign.center),
      );
    }
    if (_adaLagi) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: OutlinedButton(
            onPressed: () => _muat(),
            child: const Text('Muat lebih banyak'),
          ),
        ),
      );
    }
    return const SizedBox(height: 24);
  }
}

class _KartuProduk extends StatelessWidget {
  final Produk produk;
  final VoidCallback onTambah;
  final VoidCallback onBuka;
  const _KartuProduk({
    required this.produk,
    required this.onTambah,
    required this.onBuka,
  });

  @override
  Widget build(BuildContext context) {
    final dikeranjang = context.watch<CartState>().jumlahDi(produk.id);
    final sisaSedikit = !produk.habis && produk.stokTersedia <= 5;
    final sub = (produk.deskripsi != null && produk.deskripsi!.isNotEmpty)
        ? produk.deskripsi!
        : '1 ${produk.satuan}';

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onBuka,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              KemasanProduk(
                nama: produk.nama,
                seed: produk.kategoriId ?? produk.id,
              ),
              const SizedBox(height: 10),
              Text(
                produk.nama,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w700, height: 1.25),
              ),
              const SizedBox(height: 3),
              Text(
                sub,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11, color: Warna.teksSamar),
              ),
              if (sisaSedikit)
                Text(
                  'Sisa ${produk.stokTersedia}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Colors.orange.shade800,
                  ),
                ),
              const Spacer(),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      rupiah(produk.harga),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: Warna.primerTua,
                      ),
                    ),
                  ),
                  if (produk.habis)
                    const Text(
                      'Habis',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Colors.red,
                      ),
                    )
                  else
                    Badge(
                      isLabelVisible: dikeranjang > 0,
                      label: Text('$dikeranjang'),
                      child: Material(
                        color: Warna.mint,
                        borderRadius: BorderRadius.circular(12),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: onTambah,
                          child: const SizedBox(
                            width: 36,
                            height: 36,
                            child: Icon(Icons.add, color: Warna.primerTua),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
