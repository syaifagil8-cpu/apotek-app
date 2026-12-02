import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../core/tema.dart';
import '../models/tugas.dart';
import '../services/kurir_service.dart';
import '../state/auth_state.dart';
import '../widgets/pil_filter.dart';
import 'tugas_detail_page.dart';

class KurirTugasPage extends StatefulWidget {
  const KurirTugasPage({super.key});

  @override
  State<KurirTugasPage> createState() => _KurirTugasPageState();
}

class _KurirTugasPageState extends State<KurirTugasPage> {
  List<Tugas> _items = [];
  bool _loading = true;
  String? _error;
  Timer? _timer;
  int _f = 0;

  @override
  void initState() {
    super.initState();
    _muat();
    // Tugas baru dari admin muncul sendiri tanpa harus menarik layar.
    _timer = Timer.periodic(
      const Duration(seconds: 20),
      (_) => _muat(diam: true),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _muat({bool diam = false}) async {
    if (!diam) setState(() => _loading = true);
    try {
      final data = await KurirService.saya();
      if (mounted) {
        setState(() {
          _items = data;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted && !diam) setState(() => _error = e.detail);
    } finally {
      if (mounted && !diam) setState(() => _loading = false);
    }
  }

  Future<void> _buka(Tugas t) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => TugasDetailPage(awal: t)));
    if (mounted) _muat(diam: true);
  }

  int get _siap => _items.where((t) => t.status == 'DITUGASKAN').length;
  int get _diantar =>
      _items.where((t) => t.status == 'DALAM_PENGIRIMAN').length;

  List<Tugas> get _tampil => _items.where((t) {
    switch (_f) {
      case 1:
        return t.status == 'DITUGASKAN';
      case 2:
        return t.status == 'DALAM_PENGIRIMAN';
      default:
        return true;
    }
  }).toList();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tugas Saya'),
        actions: [
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: Warna.mint,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Text(
                'Kurir',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Warna.primerTua,
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: RefreshIndicator(onRefresh: () => _muat(diam: true), child: _isi()),
    );
  }

  Widget _isi() {
    if (_loading && _items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _items.isEmpty) {
      return ListView(
        children: [
          const SizedBox(height: 120),
          const Icon(Icons.cloud_off, size: 48, color: Warna.teksSamar),
          const SizedBox(height: 12),
          Center(child: Text(_error!, textAlign: TextAlign.center)),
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

    final auth = context.watch<AuthState>();
    final nama = auth.user?.nama.trim().split(' ').first ?? '';
    final tampil = _tampil;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        Text(
          'Halo${nama.isEmpty ? '' : ', $nama'} 👋',
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 2),
        Text(
          _items.isEmpty
              ? 'Belum ada pesanan yang perlu kamu antar.'
              : 'Ada ${_items.length} pesanan yang perlu kamu antar.',
          style: const TextStyle(fontSize: 13, color: Warna.teksSamar),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              PilFilter(
                label: 'Semua (${_items.length})',
                aktif: _f == 0,
                onTap: () => setState(() => _f = 0),
              ),
              PilFilter(
                label: 'Siap diantar ($_siap)',
                aktif: _f == 1,
                onTap: () => setState(() => _f = 1),
              ),
              PilFilter(
                label: 'Diantar ($_diantar)',
                aktif: _f == 2,
                onTap: () => setState(() => _f = 2),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (tampil.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Center(
              child: Text(
                'Tidak ada tugas di sini.',
                style: TextStyle(color: Warna.teksSamar),
              ),
            ),
          ),
        for (final t in tampil)
          Padding(padding: const EdgeInsets.only(bottom: 12), child: _kartu(t)),
        const SizedBox(height: 8),
        const Center(
          child: Text(
            'Tugas diperbarui secara otomatis',
            style: TextStyle(fontSize: 12, color: Warna.teksSamar),
          ),
        ),
      ],
    );
  }

  Widget _kartu(Tugas t) {
    final nomor = t.nomor.startsWith('#') ? t.nomor : '#${t.nomor}';
    final statusTeks = t.status == 'DALAM_PENGIRIMAN'
        ? 'Sedang diantar'
        : 'Siap diantar';

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _buka(t),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      nomor,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: Warna.primer,
                      ),
                    ),
                  ),
                  Text(
                    statusTeks,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Warna.teksSamar,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                t.pelanggan ?? '-',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (t.alamat != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    t.alamat!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.35,
                      color: Warna.teksSamar,
                    ),
                  ),
                ),
              const SizedBox(height: 10),
              Row(
                children: [
                  _lencana(t),
                  const Spacer(),
                  const Text(
                    'Detail ›',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Warna.primer,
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

  Widget _lencana(Tugas t) {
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
      teks = t.metodeBayar;
      latar = const Color(0xFFF3F4F6);
      isi = Warna.teksSamar;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: latar,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        teks,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: isi),
      ),
    );
  }
}
