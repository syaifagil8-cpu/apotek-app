import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../core/tema.dart';
import '../models/pesanan.dart';
import '../services/pesanan_service.dart';
import '../state/auth_state.dart';
import '../widgets/info_status.dart';
import '../widgets/status_chip.dart';
import 'pembayaran_qris_page.dart';

class PesananDetailPage extends StatefulWidget {
  final int id;
  const PesananDetailPage({super.key, required this.id});

  @override
  State<PesananDetailPage> createState() => _PesananDetailPageState();
}

class _Langkah {
  final String judul;
  final String? sub;
  final bool selesai;
  final bool galat;
  const _Langkah(this.judul, this.sub, this.selesai, {this.galat = false});
}

class _PesananDetailPageState extends State<PesananDetailPage> {
  Pesanan? _p;
  bool _loading = true;
  bool _aksi = false;
  String? _error;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _muat();
    // Perbarui otomatis selama pesanan belum selesai/dibatalkan.
    _timer = Timer.periodic(const Duration(seconds: 6), (_) {
      final p = _p;
      if (p != null && !p.final_ && !_aksi) _muat(diam: true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _muat({bool diam = false}) async {
    if (!diam) setState(() => _loading = true);
    try {
      final p = await PesananService.detail(widget.id);
      if (mounted) {
        setState(() {
          _p = p;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted && !diam) setState(() => _error = e.detail);
    } finally {
      if (mounted && !diam) setState(() => _loading = false);
    }
  }

  void _pesan(String teks) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(teks)));
  }

  Future<void> _salin(String teks, String label) async {
    await Clipboard.setData(ClipboardData(text: teks));
    if (mounted) _pesan('$label disalin');
  }

  Future<void> _bayar() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PembayaranQrisPage(pesananId: widget.id),
      ),
    );
    if (mounted) _muat(diam: true);
  }

  Future<void> _batal() async {
    final yakin = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Batalkan pesanan?'),
        content: const Text(
          'Pesanan yang dibatalkan tidak dapat dikembalikan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Tidak'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Ya, batalkan'),
          ),
        ],
      ),
    );
    if (yakin != true) return;

    setState(() => _aksi = true);
    try {
      await PesananService.batal(widget.id);
      _pesan('Pesanan dibatalkan.');
    } on ApiException catch (e) {
      _pesan(e.detail);
    } finally {
      if (mounted) setState(() => _aksi = false);
    }
    if (mounted) _muat(diam: true);
  }

  List<_Langkah> _langkah(Pesanan p) {
    final kStat = p.kirim?.status ?? '';
    final selesai = p.status == 'SELESAI';
    final diproses =
        p.status != 'MENUNGGU_KONFIRMASI' && p.status != 'DIBATALKAN';
    final diantar =
        p.status == 'DALAM_PENGIRIMAN' ||
        selesai ||
        kStat == 'DALAM_PENGIRIMAN' ||
        kStat == 'TERKIRIM';
    final waktuTerima = p.kirim?.waktuSampai ?? p.waktuSelesai;

    final l = <_Langkah>[
      _Langkah(
        'Pesanan dibuat',
        p.waktuPesan != null ? tanggalJam(p.waktuPesan!) : null,
        true,
      ),
    ];

    if (p.status == 'DIBATALKAN') {
      if (p.lunas) l.add(const _Langkah('Pembayaran diterima', null, true));
      l.add(
        _Langkah(
          'Pesanan dibatalkan',
          p.waktuSelesai != null ? tanggalJam(p.waktuSelesai!) : null,
          true,
          galat: true,
        ),
      );
      return l;
    }

    final langkahBayar = _Langkah(
      'Pembayaran diterima',
      p.lunas
          ? null
          : (p.metodeBayar == 'TUNAI'
                ? (p.antar ? 'Bayar tunai ke kurir' : 'Bayar tunai di apotek')
                : 'Menunggu pembayaran'),
      p.lunas,
    );

    // Tunai (antar maupun ambil): uang baru diterima di akhir, jadi langkah
    // pembayaran selalu ditaruh di bawah, tepat sebelum pesanan selesai.
    final bayarDiAkhir = p.metodeBayar == 'TUNAI';

    if (!bayarDiAkhir) l.add(langkahBayar);

    if (p.antar) {
      l.add(
        _Langkah(
          'Dalam pengantaran',
          diantar ? null : 'Menunggu kurir berangkat',
          diantar,
        ),
      );
      if (bayarDiAkhir) l.add(langkahBayar);
      final diterima = selesai || kStat == 'TERKIRIM';
      l.add(
        _Langkah(
          'Pesanan diterima',
          diterima
              ? (waktuTerima != null ? tanggalJam(waktuTerima) : null)
              : 'Menunggu pesanan tiba',
          diterima,
        ),
      );
    } else {
      l.add(
        _Langkah(
          'Pesanan diproses',
          diproses ? null : 'Menunggu konfirmasi apotek',
          diproses,
        ),
      );
      if (bayarDiAkhir) l.add(langkahBayar);
      l.add(
        _Langkah(
          'Pesanan selesai',
          selesai
              ? (p.waktuSelesai != null ? tanggalJam(p.waktuSelesai!) : null)
              : 'Ambil di apotek setelah siap',
          selesai,
        ),
      );
    }
    return l;
  }

  @override
  Widget build(BuildContext context) {
    final p = _p;
    return Scaffold(
      appBar: AppBar(title: const Text('Detail pesanan')),
      body: RefreshIndicator(
        onRefresh: () => _muat(diam: true),
        child: _isi(p),
      ),
    );
  }

  Widget _isi(Pesanan? p) {
    if (p == null) {
      if (_loading) return const Center(child: CircularProgressIndicator());
      return ListView(
        children: [
          const SizedBox(height: 120),
          const Icon(Icons.cloud_off, size: 48, color: Warna.teksSamar),
          const SizedBox(height: 12),
          Center(child: Text(_error ?? 'Pesanan tidak ditemukan.')),
          const SizedBox(height: 12),
          Center(
            child: FilledButton(
              onPressed: _muat,
              child: const Text('Coba lagi'),
            ),
          ),
        ],
      );
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        _banner(p),
        const SizedBox(height: 12),
        _kartuBayar(p),
        const SizedBox(height: 12),
        _kartuTimeline(p),
        const SizedBox(height: 12),
        _kartuAlamat(p),
        if (p.kirim?.kurir != null) ...[
          const SizedBox(height: 12),
          _kartuKurir(p),
        ],
        const SizedBox(height: 12),
        _kartuBarang(p),
        if (p.bisaDibatalkan) ...[
          const SizedBox(height: 20),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
            onPressed: _aksi ? null : _batal,
            icon: const Icon(Icons.cancel_outlined),
            label: const Text('Batalkan pesanan'),
          ),
        ] else if (!p.final_ && !p.lunas) ...[
          const SizedBox(height: 16),
          const Text(
            'Pesanan yang sudah diproses tidak bisa dibatalkan dari aplikasi. Hubungi apotek bila perlu.',
            style: TextStyle(fontSize: 12, color: Warna.teksSamar),
          ),
        ],
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _banner(Pesanan p) {
    final i = infoPesanan(p);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: i.latar,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(i.ikon, color: i.isi, size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  i.judul,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: i.isi,
                  ),
                ),
                if (i.sub.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      i.sub,
                      style: TextStyle(fontSize: 13, color: i.isi),
                    ),
                  ),
              ],
            ),
          ),
          StatusChip(status: p.status),
        ],
      ),
    );
  }

  Widget _kartuBayar(Pesanan p) {
    final lunas = p.lunas;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Pembayaran',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                ),
                Text(
                  '${p.metodeBayar} · ${p.bayar?.label ?? '-'}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: lunas ? Warna.primerTua : Colors.orange.shade800,
                  ),
                ),
              ],
            ),
            if (p.perluBayarQris) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _bayar,
                  icon: const Icon(Icons.qr_code_2),
                  label: const Text('Bayar sekarang'),
                ),
              ),
            ] else if (!lunas && !p.final_ && p.metodeBayar == 'TUNAI')
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  p.antar
                      ? 'Bayar tunai ke kurir saat barang tiba.'
                      : 'Bayar tunai di apotek saat mengambil pesanan.',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Warna.teksSamar,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _kartuTimeline(Pesanan p) {
    final langkah = _langkah(p);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Perjalanan pesanan',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 14),
            for (var i = 0; i < langkah.length; i++)
              _barisLangkah(
                langkah[i],
                terakhir: i == langkah.length - 1,
                lanjutSelesai: i + 1 < langkah.length && langkah[i + 1].selesai,
              ),
          ],
        ),
      ),
    );
  }

  Widget _barisLangkah(
    _Langkah l, {
    required bool terakhir,
    required bool lanjutSelesai,
  }) {
    final Color warna = l.galat
        ? Colors.red.shade600
        : (l.selesai ? Warna.primer : const Color(0xFFE5E7EB));

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 24,
            child: Column(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: warna,
                    shape: BoxShape.circle,
                  ),
                  child: l.selesai
                      ? Icon(
                          l.galat ? Icons.close : Icons.check,
                          size: 15,
                          color: Colors.white,
                        )
                      : null,
                ),
                if (!terakhir)
                  Expanded(
                    child: Container(
                      width: 2,
                      color: (l.selesai && lanjutSelesai)
                          ? Warna.primer
                          : const Color(0xFFE5E7EB),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: terakhir ? 0 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l.judul,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: l.selesai ? Warna.teks : Warna.teksSamar,
                    ),
                  ),
                  if (l.sub != null)
                    Text(
                      l.sub!,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Warna.teksSamar,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _kartuAlamat(Pesanan p) {
    final u = context.read<AuthState>().user;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              p.antar ? Icons.location_on_outlined : Icons.storefront_outlined,
              color: Warna.primer,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.antar ? 'Alamat pengantaran' : 'Pengambilan',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  if (p.antar) ...[
                    if (u != null)
                      Text(
                        u.nama,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    if (p.alamat != null)
                      Text(
                        p.alamat!,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.4,
                          color: Warna.teksSamar,
                        ),
                      ),
                    if (u?.telepon != null)
                      Text(
                        u!.telepon!,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Warna.teksSamar,
                        ),
                      ),
                  ] else
                    const Text(
                      'Ambil sendiri di apotek.',
                      style: TextStyle(fontSize: 13, color: Warna.teksSamar),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _kartuKurir(Pesanan p) {
    final k = p.kirim!;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    k.kurir!,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Text(
                    'Kurir Anda',
                    style: TextStyle(fontSize: 12, color: Warna.teksSamar),
                  ),
                ],
              ),
            ),
            if (k.telepon != null)
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  backgroundColor: Warna.mint,
                  foregroundColor: Warna.primerTua,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                ),
                onPressed: () => _salin(k.telepon!, 'Nomor kurir'),
                icon: const Icon(Icons.call_outlined, size: 18),
                label: const Text('Salin nomor'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _kartuBarang(Pesanan p) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Barang (${p.jumlahBarang})',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            for (final it in p.items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${it.nama}  ×${it.jumlah} ${it.satuan}',
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                    Text(
                      rupiah(it.subtotal),
                      style: const TextStyle(fontSize: 13),
                    ),
                  ],
                ),
              ),
            const Divider(height: 24, color: Warna.garis),
            _barisHarga('Subtotal', rupiah(p.subtotal)),
            if (p.antar)
              _barisHarga(
                'Ongkos kirim',
                p.ongkir == 0 ? 'Gratis' : rupiah(p.ongkir),
              ),
            const SizedBox(height: 6),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Total',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                ),
                Text(
                  rupiah(p.total),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Warna.primerTua,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _barisHarga(String label, String nilai) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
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
