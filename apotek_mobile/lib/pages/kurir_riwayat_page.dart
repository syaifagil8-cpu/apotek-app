import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../core/tema.dart';
import '../models/tugas.dart';
import '../services/kurir_service.dart';
import '../widgets/chip_pengiriman.dart';

class KurirRiwayatPage extends StatefulWidget {
  const KurirRiwayatPage({super.key});

  @override
  State<KurirRiwayatPage> createState() => _KurirRiwayatPageState();
}

class _KurirRiwayatPageState extends State<KurirRiwayatPage> {
  final List<Tugas> _items = [];
  int _halaman = 0;
  bool _adaLagi = false;
  bool _loading = false;
  String? _error;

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
      final h = await KurirService.riwayat(halaman: _halaman + 1);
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Riwayat')),
      body: RefreshIndicator(
        onRefresh: () => _muat(reset: true),
        child: _isi(),
      ),
    );
  }

  Widget _isi() {
    if (_items.isEmpty && _loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_items.isEmpty && _error != null) {
      return ListView(
        children: [
          const SizedBox(height: 120),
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
    if (_items.isEmpty) {
      return ListView(
        children: const [
          SizedBox(height: 120),
          Center(
            child: Text(
              'Belum ada riwayat pengantaran.',
              style: TextStyle(color: Warna.teksSamar),
            ),
          ),
        ],
      );
    }

    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      itemCount: _items.length + 1,
      itemBuilder: (_, i) {
        if (i < _items.length) return _kartu(_items[i]);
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
      },
    );
  }

  Widget _kartu(Tugas t) {
    final nomor = t.nomor.startsWith('#') ? t.nomor : '#${t.nomor}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      nomor,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: Warna.primer,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      t.pelanggan ?? '-',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (t.waktuSampai != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          tanggalJam(t.waktuSampai!),
                          style: const TextStyle(
                            fontSize: 12,
                            color: Warna.teksSamar,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    rupiah(t.total),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ChipPengiriman(status: t.status),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
