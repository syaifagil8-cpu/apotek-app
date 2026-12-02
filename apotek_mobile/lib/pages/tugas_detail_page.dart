import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../core/tema.dart';
import '../models/tugas.dart';
import '../services/kurir_service.dart';
import 'terima_tunai_page.dart';

class TugasDetailPage extends StatefulWidget {
  final Tugas awal;
  const TugasDetailPage({super.key, required this.awal});

  @override
  State<TugasDetailPage> createState() => _TugasDetailPageState();
}

class _TugasDetailPageState extends State<TugasDetailPage> {
  late Tugas _t = widget.awal;
  bool _aksi = false;

  void _pesan(String teks) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(teks)));
  }

  Future<void> _salin(String teks, String label) async {
    await Clipboard.setData(ClipboardData(text: teks));
    if (mounted) _pesan('$label disalin');
  }

  /// Memuat ulang dari server. Kalau tugas sudah tidak ada di daftar aktif
  /// (terkirim/gagal), kembali ke daftar.
  Future<void> _segarkan(String? pesanSelesai) async {
    try {
      final daftar = await KurirService.saya();
      final ada = daftar.where((e) => e.id == _t.id).toList();
      if (!mounted) return;
      if (ada.isEmpty) {
        if (pesanSelesai != null) _pesan(pesanSelesai);
        Navigator.of(context).pop();
        return;
      }
      setState(() => _t = ada.first);
    } on ApiException catch (e) {
      if (mounted) _pesan(e.detail);
    }
  }

  Future<bool> _konfirmasi(String judul, String isi, String ya) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(judul),
        content: Text(isi),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(ya),
          ),
        ],
      ),
    );
    return r == true;
  }

  Future<void> _jalankan(
    Future<void> Function() kerja,
    String? pesanSelesai,
  ) async {
    setState(() => _aksi = true);
    try {
      await kerja();
      await _segarkan(pesanSelesai);
    } on ApiException catch (e) {
      if (mounted) {
        _pesan(e.detail);
        await _segarkan(null);
      }
    } finally {
      if (mounted) setState(() => _aksi = false);
    }
  }

  Future<void> _mulai() => _jalankan(
    () => KurirService.ubahStatus(_t.id, 'DALAM_PENGIRIMAN'),
    'Pengantaran dimulai.',
  );

  Future<void> _sudahSampai() async {
    // Pesanan tunai yang belum dibayar: tagih dulu, lalu tandai terkirim.
    if (_t.perluTagihTunai) {
      final ok = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => TerimaTunaiPage(tugas: _t)),
      );
      if (ok != true || !mounted) return;
      await _jalankan(
        () => KurirService.ubahStatus(_t.id, 'TERKIRIM'),
        'Pembayaran tunai dicatat. Pesanan terkirim.',
      );
      return;
    }

    final yakin = await _konfirmasi(
      'Sudah sampai?',
      'Tandai pesanan ${_t.nomor} sudah diterima pelanggan.',
      'Ya, terkirim',
    );
    if (!yakin) return;
    await _jalankan(
      () => KurirService.ubahStatus(_t.id, 'TERKIRIM'),
      'Pesanan ditandai terkirim.',
    );
  }

  Future<void> _gagal() async {
    final ok = await _konfirmasi(
      'Gagal antar?',
      'Tandai pengantaran ${_t.nomor} sebagai gagal.',
      'Ya, gagal',
    );
    if (!ok) return;
    await _jalankan(
      () => KurirService.ubahStatus(_t.id, 'GAGAL'),
      'Pengantaran ditandai gagal.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = _t;
    final nomor = t.nomor.startsWith('#') ? t.nomor : '#${t.nomor}';
    final dalamJalan = t.status == 'DALAM_PENGIRIMAN';

    return Scaffold(
      appBar: AppBar(title: const Text('Detail Tugas')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Warna.mint,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.local_shipping_outlined,
                  color: Warna.primerTua,
                ),
                const SizedBox(width: 10),
                Text(
                  dalamJalan ? 'Dalam pengantaran' : 'Pesanan siap diantar',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Warna.primerTua,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'ALAMAT PENGANTARAN',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.6,
                                color: Warna.teksSamar,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              t.pelanggan ?? '-',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (t.telepon != null)
                        FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(
                            backgroundColor: Warna.mint,
                            foregroundColor: Warna.primerTua,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                          ),
                          onPressed: () => _salin(t.telepon!, 'Nomor telepon'),
                          icon: const Icon(Icons.call_outlined, size: 18),
                          label: const Text('Salin nomor'),
                        ),
                    ],
                  ),
                  if (t.telepon != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        t.telepon!,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Warna.teksSamar,
                        ),
                      ),
                    ),
                  if (t.alamat != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      t.alamat!,
                      style: const TextStyle(fontSize: 14, height: 1.45),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(0, 36),
                        ),
                        onPressed: () => _salin(t.alamat!, 'Alamat'),
                        icon: const Icon(Icons.copy, size: 16),
                        label: const Text('Salin alamat'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Rincian pesanan',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Text(
                        nomor,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: Warna.primer,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  for (final it in t.items)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              it.nama,
                              style: const TextStyle(fontSize: 13.5),
                            ),
                          ),
                          Text(
                            '${it.jumlah} ${it.satuan}',
                            style: const TextStyle(
                              fontSize: 13,
                              color: Warna.teksSamar,
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (t.items.isEmpty) const Text('-'),
                  const Divider(height: 24, color: Warna.garis),
                  _baris('Subtotal', rupiah(t.subtotal)),
                  _baris(
                    'Ongkos kirim',
                    t.ongkir == 0 ? 'Gratis' : rupiah(t.ongkir),
                  ),
                  _baris('Total', rupiah(t.total), tebal: true),
                  const SizedBox(height: 12),
                  _kotakBayar(t),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Warna.garis)),
        ),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _aksi ? null : (dalamJalan ? _sudahSampai : _mulai),
                child: _aksi
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(dalamJalan ? 'Sudah sampai' : 'Mulai antar'),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: _aksi ? null : _gagal,
                child: const Text('Gagal antar'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _kotakBayar(Tugas t) {
    String teks;
    Color latar;
    Color isi;
    if (t.perluTagihTunai) {
      teks = 'TUNAI · Tagih ${rupiah(t.total)}';
      latar = Warna.peringatanIsi;
      isi = Warna.peringatanTeks;
    } else if (t.lunas) {
      teks = 'Sudah dibayar';
      latar = const Color(0xFFDCFCE7);
      isi = const Color(0xFF166534);
    } else {
      teks = 'Pembayaran ${t.metodeBayar}';
      latar = const Color(0xFFF3F4F6);
      isi = Warna.teksSamar;
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: latar,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        teks,
        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: isi),
      ),
    );
  }

  Widget _baris(String label, String nilai, {bool tebal = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: tebal ? FontWeight.w800 : FontWeight.w400,
              color: tebal ? Warna.teks : Warna.teksSamar,
            ),
          ),
        ),
        Text(
          nilai,
          style: TextStyle(
            fontSize: 13,
            fontWeight: tebal ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}
