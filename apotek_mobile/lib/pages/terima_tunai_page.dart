import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../core/tema.dart';
import '../models/tugas.dart';
import '../services/kurir_service.dart';

/// "38000" -> "38.000"
String _ribuan(String digits) {
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write('.');
    buf.write(digits[i]);
  }
  return buf.toString();
}

class _RibuanFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue lama,
    TextEditingValue baru,
  ) {
    var digits = baru.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return const TextEditingValue(text: '');
    if (digits.length > 10) digits = digits.substring(0, 10);
    final s = _ribuan(digits);
    return TextEditingValue(
      text: s,
      selection: TextSelection.collapsed(offset: s.length),
    );
  }
}

class TerimaTunaiPage extends StatefulWidget {
  final Tugas tugas;
  const TerimaTunaiPage({super.key, required this.tugas});

  @override
  State<TerimaTunaiPage> createState() => _TerimaTunaiPageState();
}

class _TerimaTunaiPageState extends State<TerimaTunaiPage> {
  late final TextEditingController _ctrl;
  bool _loading = false;
  String? _error;

  int get _tagih => widget.tugas.total.round();
  int get _diterima => int.tryParse(_ctrl.text.replaceAll('.', '')) ?? 0;
  int get _selisih => _diterima - _tagih;

  @override
  void initState() {
    super.initState();
    // Bawaan: uang pas. Kurir tinggal mengubah kalau pelanggan membayar lebih.
    _ctrl = TextEditingController(text: _ribuan('$_tagih'));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _catat() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      // Yang dicatat sebagai pembayaran adalah total tagihan. Uang diterima
      // hanya dipakai untuk menghitung kembalian di layar ini.
      await KurirService.terimaTunai(widget.tugas.id, widget.tugas.total);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.detail);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.tugas;
    final nomor = t.nomor.startsWith('#') ? t.nomor : '#${t.nomor}';
    final kurang = _selisih < 0;
    final cukup = !kurang;

    return Scaffold(
      appBar: AppBar(title: const Text('Terima Tunai')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_error != null)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.red.shade200),
              ),
              child: Text(
                _error!,
                style: TextStyle(color: Colors.red.shade900),
              ),
            ),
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
            'Pembayaran ${t.pelanggan ?? ''}'.trim(),
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          const Text(
            'Catat uang tunai yang diterima dari pelanggan.',
            style: TextStyle(fontSize: 13, color: Warna.teksSamar),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Warna.peringatanLatar,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFFDE68A)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'TOTAL YANG HARUS DITAGIH',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: Warna.peringatanTeks,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  rupiah(t.total),
                  style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    color: Warna.peringatanTeks,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Pembayaran tunai saat pesanan diterima',
                  style: TextStyle(fontSize: 12, color: Warna.peringatanTeks),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _baris('Subtotal produk', rupiah(t.subtotal)),
          _baris('Ongkos kirim', t.ongkir == 0 ? 'Gratis' : rupiah(t.ongkir)),
          const SizedBox(height: 20),
          const Text(
            'Uang diterima',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _ctrl,
            keyboardType: TextInputType.number,
            inputFormatters: [_RibuanFormatter()],
            onChanged: (_) => setState(() {}),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            decoration: const InputDecoration(
              prefixText: 'Rp  ',
              helperText: 'Masukkan jumlah uang yang diserahkan pelanggan.',
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: kurang ? const Color(0xFFFEE2E2) : Warna.mint,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    kurang ? 'Uang kurang' : 'Kembalian',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: kurang ? const Color(0xFFB91C1C) : Warna.primerTua,
                    ),
                  ),
                ),
                Text(
                  rupiah(_selisih.abs()),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: kurang ? const Color(0xFFB91C1C) : Warna.primerTua,
                  ),
                ),
              ],
            ),
          ),
          if (cukup && _selisih > 0)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                'Kembalikan ${rupiah(_selisih)} kepada pelanggan sebelum mencatat pembayaran.',
                style: const TextStyle(
                  fontSize: 12.5,
                  height: 1.4,
                  color: Warna.teksSamar,
                ),
              ),
            ),
          if (kurang)
            const Padding(
              padding: EdgeInsets.only(top: 10),
              child: Text(
                'Uang yang diterima belum mencukupi total tagihan.',
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.4,
                  color: Warna.teksSamar,
                ),
              ),
            ),
          const SizedBox(height: 8),
          const Text(
            'Yang dicatat sebagai pembayaran adalah total tagihan.',
            style: TextStyle(fontSize: 12, color: Warna.teksSamar),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Warna.garis)),
        ),
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Pastikan nominal uang yang diterima sudah sesuai.',
              style: TextStyle(fontSize: 12, color: Warna.teksSamar),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: (_loading || kurang) ? null : _catat,
                child: _loading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Catat pembayaran'),
              ),
            ),
          ],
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
