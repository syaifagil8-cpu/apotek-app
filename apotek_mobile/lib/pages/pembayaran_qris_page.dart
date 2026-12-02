import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../core/tema.dart';
import '../models/pesanan.dart';
import '../services/pesanan_service.dart';
import 'pesanan_detail_page.dart';

class PembayaranQrisPage extends StatefulWidget {
  final int pesananId;
  const PembayaranQrisPage({super.key, required this.pesananId});

  @override
  State<PembayaranQrisPage> createState() => _PembayaranQrisPageState();
}

class _PembayaranQrisPageState extends State<PembayaranQrisPage> {
  Pesanan? _p;
  bool _loading = true;
  bool _cek = false;
  bool _aksi = false;
  String? _error;
  Duration? _sisa;
  Timer? _poll;
  Timer? _tik;

  @override
  void initState() {
    super.initState();
    _muat();
    // Status pembayaran diperiksa berkala; hitung mundur berjalan tiap detik.
    _poll = Timer.periodic(const Duration(seconds: 4), (_) {
      final p = _p;
      if (p != null && !p.lunas && !p.final_) _muat();
    });
    _tik = Timer.periodic(const Duration(seconds: 1), (_) => _hitung());
  }

  @override
  void dispose() {
    _poll?.cancel();
    _tik?.cancel();
    super.dispose();
  }

  void _hitung() {
    final k = _p?.kedaluwarsa;
    if (k == null || !mounted) return;
    final sisa = k.difference(DateTime.now());
    setState(() => _sisa = sisa.isNegative ? Duration.zero : sisa);
  }

  /// Mengembalikan pesan galat, atau null kalau berhasil.
  Future<String?> _muat() async {
    try {
      final p = await PesananService.detail(widget.pesananId);
      if (!mounted) return null;
      setState(() {
        _p = p;
        _loading = false;
        _error = null;
      });
      _hitung();
      return null;
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          if (_p == null) _error = e.detail;
        });
      }
      return e.detail;
    }
  }

  void _pesan(String teks) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(teks)));
  }

  Future<void> _cekManual() async {
    setState(() => _cek = true);
    final galat = await _muat();
    if (!mounted) return;
    setState(() => _cek = false);
    if (galat != null) {
      _pesan(galat);
      return;
    }
    final p = _p;
    if (p != null && !p.lunas && !p.final_) {
      _pesan('Pembayaran belum diterima.');
    }
  }

  Future<void> _simulasi() async {
    setState(() => _aksi = true);
    try {
      await PesananService.simulasiBayar(widget.pesananId);
    } on ApiException catch (e) {
      if (mounted) _pesan(e.detail);
    }
    if (mounted) setState(() => _aksi = false);
    await _muat();
  }

  void _lihatPesanan() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => PesananDetailPage(id: widget.pesananId),
      ),
    );
  }

  void _keBeranda() => Navigator.of(context).popUntil((route) => route.isFirst);

  bool get _habis =>
      _p?.kedaluwarsa != null && _sisa != null && _sisa! <= Duration.zero;

  String _mmss(Duration d) {
    final m = d.inMinutes.toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  void _caraBayar() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Cara membayar dengan QRIS',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 14),
            _langkah(
              1,
              'Buka aplikasi bank atau dompet digital yang mendukung QRIS.',
            ),
            _langkah(2, 'Pilih menu Scan atau Bayar dengan QR.'),
            _langkah(3, 'Arahkan kamera ke kode QR di layar ini.'),
            _langkah(
              4,
              'Periksa nominal, lalu konfirmasi. Halaman ini akan berubah otomatis setelah pembayaran diterima.',
            ),
          ],
        ),
      ),
    );
  }

  Widget _langkah(int no, String teks) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: Warna.mint,
            shape: BoxShape.circle,
          ),
          child: Text(
            '$no',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: Warna.primerTua,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            teks,
            style: const TextStyle(fontSize: 13.5, height: 1.4),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final p = _p;
    final dibatalkan = p?.status == 'DIBATALKAN';
    final tagih = p != null && !p.lunas && !dibatalkan && !_habis;

    return Scaffold(
      appBar: AppBar(title: const Text('Pembayaran QRIS')),
      body: _isi(p, dibatalkan),
      bottomNavigationBar: tagih
          ? Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Warna.garis)),
              ),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _cek ? null : _cekManual,
                  child: _cek
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Cek status pembayaran'),
                ),
              ),
            )
          : null,
    );
  }

  Widget _isi(Pesanan? p, bool dibatalkan) {
    if (p == null) {
      if (_loading) return const Center(child: CircularProgressIndicator());
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off, size: 48, color: Warna.teksSamar),
              const SizedBox(height: 12),
              Text(
                _error ?? 'Pesanan tidak ditemukan.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () {
                  setState(() => _loading = true);
                  _muat();
                },
                child: const Text('Coba lagi'),
              ),
            ],
          ),
        ),
      );
    }

    if (p.lunas) return _berhasil(p);
    if (dibatalkan) return _gagal(p, 'Pesanan dibatalkan');
    if (_habis) return _gagal(p, 'Waktu pembayaran habis');
    return _tagihan(p);
  }

  Widget _bungkus(Widget anak) => SingleChildScrollView(
    padding: const EdgeInsets.all(16),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: anak,
      ),
    ),
  );

  Widget _tagihan(Pesanan p) {
    final sisa = _sisa;
    return _bungkus(
      Column(
        children: [
          const SizedBox(height: 4),
          const Text(
            'Total pembayaran',
            style: TextStyle(fontSize: 13, color: Warna.teksSamar),
          ),
          const SizedBox(height: 4),
          Text(
            rupiah(p.total),
            style: const TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w800,
              color: Warna.primerTua,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'No. ${p.nomor}',
            style: const TextStyle(fontSize: 12, color: Warna.teksSamar),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const Text(
                    'QRIS',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Apotek Dewi',
                    style: TextStyle(fontSize: 12, color: Warna.teksSamar),
                  ),
                  const SizedBox(height: 16),
                  QrImageView(
                    data: p.bayar?.referensi ?? p.nomor,
                    size: 220,
                    backgroundColor: Colors.white,
                    eyeStyle: const QrEyeStyle(
                      eyeShape: QrEyeShape.square,
                      color: Warna.teks,
                    ),
                    dataModuleStyle: const QrDataModuleStyle(
                      dataModuleShape: QrDataModuleShape.square,
                      color: Warna.teks,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    p.bayar?.referensi ?? p.nomor,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                      color: Warna.teksSamar,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Mode simulasi · belum terhubung ke penyedia QRIS',
                    style: TextStyle(fontSize: 10.5, color: Warna.teksSamar),
                  ),
                ],
              ),
            ),
          ),
          if (sisa != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: Warna.peringatanLatar,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.timer_outlined,
                    size: 20,
                    color: Warna.peringatanTeks,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Selesaikan dalam',
                      style: TextStyle(
                        fontSize: 13,
                        color: Warna.peringatanTeks,
                      ),
                    ),
                  ),
                  Text(
                    _mmss(sisa),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: Warna.peringatanTeks,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          const Text(
            'Pindai kode dengan aplikasi bank atau dompet digital yang mendukung QRIS.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.4,
              color: Warna.teksSamar,
            ),
          ),
          TextButton.icon(
            onPressed: _caraBayar,
            icon: const Icon(Icons.help_outline, size: 18),
            label: const Text('Cara membayar dengan QRIS'),
          ),
          if (kDebugMode) ...[
            const SizedBox(height: 4),
            OutlinedButton.icon(
              onPressed: _aksi ? null : _simulasi,
              icon: const Icon(Icons.bolt),
              label: const Text('Simulasikan pembayaran berhasil'),
            ),
          ],
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _berhasil(Pesanan p) => _bungkus(
    Column(
      children: [
        const SizedBox(height: 48),
        const Icon(Icons.check_circle, size: 80, color: Warna.primer),
        const SizedBox(height: 16),
        const Text(
          'Pembayaran berhasil',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Text(
          'No. ${p.nomor}',
          style: const TextStyle(fontSize: 13, color: Warna.teksSamar),
        ),
        const SizedBox(height: 12),
        Text(
          rupiah(p.total),
          style: const TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            color: Warna.primerTua,
          ),
        ),
        const SizedBox(height: 28),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _lihatPesanan,
            child: const Text('Lihat pesanan'),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: _keBeranda,
            child: const Text('Kembali ke beranda'),
          ),
        ),
      ],
    ),
  );

  Widget _gagal(Pesanan p, String judul) => _bungkus(
    Column(
      children: [
        const SizedBox(height: 48),
        Icon(Icons.timer_off_outlined, size: 72, color: Colors.orange.shade700),
        const SizedBox(height: 16),
        Text(
          judul,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Text(
          'No. ${p.nomor}',
          style: const TextStyle(fontSize: 13, color: Warna.teksSamar),
        ),
        const SizedBox(height: 12),
        const Text(
          'Pembayaran tidak dapat dilanjutkan lagi. Cek statusnya di Pesanan saya, atau buat pesanan baru.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, height: 1.4, color: Warna.teksSamar),
        ),
        const SizedBox(height: 28),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _lihatPesanan,
            child: const Text('Lihat pesanan'),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: _keBeranda,
            child: const Text('Kembali ke beranda'),
          ),
        ),
      ],
    ),
  );
}
