import 'package:flutter/material.dart';

import '../core/format.dart';
import 'pesanan_detail_page.dart';

class PesananBerhasilPage extends StatelessWidget {
  final Map<String, dynamic> data;
  final double totalLokal;
  final String pemenuhan;
  final String pembayaran;

  const PesananBerhasilPage({
    super.key,
    required this.data,
    required this.totalLokal,
    required this.pemenuhan,
    required this.pembayaran,
  });

  /// Total dari server kalau ada, kalau tidak pakai hitungan lokal.
  double get _total {
    for (final k in ['total_harga', 'total_bayar', 'total']) {
      final v = data[k];
      if (v is num) return v.toDouble();
      final p = double.tryParse('${v ?? ''}');
      if (p != null) return p;
    }
    return totalLokal;
  }

  String get _nomor =>
      '${data['kode_pesanan'] ?? data['nomor_pesanan'] ?? '#${data['id'] ?? '-'}'}';

  String get _petunjuk {
    if (pembayaran == 'QRIS') {
      return 'Pesananmu sudah tercatat. Pembayaran QRIS akan tersedia '
          'di halaman Pesanan saya.';
    }
    return pemenuhan == 'ANTAR'
        ? 'Siapkan uang tunai. Pembayaran dilakukan ke kurir saat barang tiba.'
        : 'Bayar tunai di apotek saat mengambil pesanan.';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.check_circle, size: 72, color: cs.primary),
                  const SizedBox(height: 12),
                  const Text(
                    'Pesanan dibuat',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Nomor pesanan $_nomor',
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    rupiah(_total),
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(_petunjuk, textAlign: TextAlign.center),
                  const SizedBox(height: 24),
                  if (data['id'] is num) ...[
                    FilledButton.tonal(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => PesananDetailPage(
                            id: (data['id'] as num).toInt(),
                          ),
                        ),
                      ),
                      child: Text(
                        pembayaran == 'QRIS'
                            ? 'Lihat QR pembayaran'
                            : 'Lihat pesanan',
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  FilledButton(
                    onPressed: () => Navigator.of(
                      context,
                    ).popUntil((route) => route.isFirst),
                    child: const Text('Kembali ke katalog'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
