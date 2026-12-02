import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../core/tema.dart';
import '../models/app_user.dart';
import '../services/pesanan_service.dart';
import '../state/auth_state.dart';
import '../state/cart_state.dart';
import 'pesanan_berhasil_page.dart';
import 'pembayaran_qris_page.dart';

class CheckoutPage extends StatefulWidget {
  /// Besar ongkir untuk pesanan antar, dari server.
  final double ongkirAntar;
  const CheckoutPage({super.key, required this.ongkirAntar});

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  final _form = GlobalKey<FormState>();
  final _alamat = TextEditingController();
  String _pemenuhan = 'ANTAR';
  String _pembayaran = 'QRIS';
  bool _ubahAlamat = false;
  bool _simpanAlamat = false;
  bool _loading = false;
  String? _error;

  bool get _antar => _pemenuhan == 'ANTAR';

  @override
  void initState() {
    super.initState();
    // Alamat dari profil langsung terisi; bisa diubah untuk pesanan ini saja.
    _alamat.text = context.read<AuthState>().user?.alamat ?? '';
    _ubahAlamat = _alamat.text.trim().isEmpty;
  }

  @override
  void dispose() {
    _alamat.dispose();
    super.dispose();
  }

  void _toggleUbah() {
    if (_ubahAlamat && !_form.currentState!.validate()) return;
    setState(() => _ubahAlamat = !_ubahAlamat);
  }

  Future<void> _buat(double totalLokal) async {
    if (!_form.currentState!.validate()) return;
    final cart = context.read<CartState>();
    final auth = context.read<AuthState>();
    final items = cart.items;
    final alamat = _alamat.text.trim();

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final hasil = await PesananService.buat(
        items: items,
        pemenuhan: _pemenuhan,
        pembayaran: _pembayaran,
        alamat: _antar ? alamat : null,
      );
      cart.kosongkan();

      // Pesanan sudah jadi. Menyimpan alamat ke profil hanya tambahan, jadi
      // kegagalannya tidak boleh membatalkan alur sukses.
      final u = auth.user;
      if (_antar && _simpanAlamat && u != null) {
        try {
          await auth.perbaruiProfil(
            nama: u.nama,
            telepon: u.telepon,
            alamat: alamat,
          );
        } on ApiException {
          // diabaikan
        }
      }

      if (!mounted) return;
      final idPesanan = hasil['id'];
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => (_pembayaran == 'QRIS' && idPesanan is num)
              ? PembayaranQrisPage(pesananId: idPesanan.toInt())
              : PesananBerhasilPage(
                  data: hasil,
                  totalLokal: totalLokal,
                  pemenuhan: _pemenuhan,
                  pembayaran: _pembayaran,
                ),
        ),
        (r) => r.isFirst,
      );
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.detail);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartState>();
    final user = context.watch<AuthState>().user;

    final subtotal = cart.total;
    final ongkir = _antar ? widget.ongkirAntar : 0.0;
    final total = subtotal + ongkir;

    final alamatBeda =
        _alamat.text.trim().isNotEmpty &&
        _alamat.text.trim() != (user?.alamat ?? '').trim();

    return Scaffold(
      appBar: AppBar(title: const Text('Buat pesanan')),
      body: Form(
        key: _form,
        child: ListView(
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
            _judul('Mau terima dengan cara apa?'),
            Row(
              children: [
                Expanded(
                  child: _Pilihan(
                    aktif: _antar,
                    onTap: () => setState(() => _pemenuhan = 'ANTAR'),
                    isi: _isiPemenuhan(
                      Icons.local_shipping_outlined,
                      'Diantar',
                      _antar,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _Pilihan(
                    aktif: !_antar,
                    onTap: () => setState(() => _pemenuhan = 'AMBIL'),
                    isi: _isiPemenuhan(
                      Icons.shopping_bag_outlined,
                      'Ambil di apotek',
                      !_antar,
                    ),
                  ),
                ),
              ],
            ),
            if (_antar) ...[
              const SizedBox(height: 12),
              _kartuAlamat(user, alamatBeda),
            ],
            const SizedBox(height: 20),
            _judul('Metode pembayaran'),
            Row(
              children: [
                Expanded(
                  child: _Pilihan(
                    aktif: _pembayaran == 'QRIS',
                    onTap: () => setState(() => _pembayaran = 'QRIS'),
                    isi: _isiBayar('QRIS', _pembayaran == 'QRIS'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _Pilihan(
                    aktif: _pembayaran == 'TUNAI',
                    onTap: () => setState(() => _pembayaran = 'TUNAI'),
                    isi: _isiBayar('Tunai', _pembayaran == 'TUNAI'),
                  ),
                ),
              ],
            ),
            if (_pembayaran == 'TUNAI')
              Padding(
                padding: const EdgeInsets.only(top: 8, left: 4),
                child: Text(
                  _antar
                      ? 'Bayar tunai ke kurir saat barang tiba.'
                      : 'Bayar tunai di apotek saat mengambil pesanan.',
                  style: const TextStyle(fontSize: 12, color: Warna.teksSamar),
                ),
              ),
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Ringkasan pembayaran',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _barisHarga(
                      'Subtotal (${cart.jumlahTotal} barang)',
                      rupiah(subtotal),
                    ),
                    if (_antar)
                      _barisHarga(
                        'Ongkos kirim',
                        ongkir == 0 ? 'Gratis' : rupiah(ongkir),
                      ),
                    const Divider(height: 24, color: Warna.garis),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Total pembayaran',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Text(
                          rupiah(total),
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
        ),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Warna.garis)),
        ),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _loading ? null : () => _buat(total),
            child: _loading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Text('Buat pesanan · ${rupiah(total)}'),
          ),
        ),
      ),
    );
  }

  Widget _judul(String teks) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(
      teks,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
    ),
  );

  Widget _isiPemenuhan(IconData ikon, String label, bool aktif) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Icon(ikon, size: 20, color: aktif ? Warna.primerTua : Warna.teksSamar),
      const SizedBox(width: 8),
      Flexible(
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: aktif ? Warna.primerTua : Warna.teks,
          ),
        ),
      ),
    ],
  );

  Widget _isiBayar(String label, bool aktif) => Row(
    children: [
      Expanded(
        child: Text(
          label,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ),
      Icon(
        aktif ? Icons.radio_button_checked : Icons.radio_button_unchecked,
        size: 20,
        color: aktif ? Warna.primer : Warna.teksSamar,
      ),
    ],
  );

  Widget _barisHarga(String label, String nilai) => Padding(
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

  Widget _kartuAlamat(AppUser? u, bool beda) {
    final identitas = [
      u?.nama,
      u?.telepon,
    ].where((e) => e != null && e.isNotEmpty).join(' · ');

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.location_on_outlined,
                  color: Warna.primer,
                  size: 22,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Alamat pengiriman',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                ),
                TextButton(
                  onPressed: _toggleUbah,
                  child: Text(_ubahAlamat ? 'Selesai' : 'Ubah'),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (identitas.isNotEmpty)
                    Text(
                      identitas,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  const SizedBox(height: 6),
                  if (_ubahAlamat)
                    TextFormField(
                      controller: _alamat,
                      maxLines: 3,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        hintText: 'Tulis alamat lengkap pengiriman',
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Alamat wajib diisi untuk pesanan antar'
                          : null,
                    )
                  else
                    Text(
                      _alamat.text.trim(),
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        color: Warna.teksSamar,
                      ),
                    ),
                  if (beda)
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      dense: true,
                      value: _simpanAlamat,
                      onChanged: (v) =>
                          setState(() => _simpanAlamat = v ?? false),
                      title: const Text(
                        'Simpan sebagai alamat di profil',
                        style: TextStyle(fontSize: 13),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Pilihan extends StatelessWidget {
  final bool aktif;
  final VoidCallback onTap;
  final Widget isi;

  const _Pilihan({required this.aktif, required this.onTap, required this.isi});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: aktif ? Warna.mint : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: aktif ? Warna.primer : Warna.garis,
          width: aktif ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
          child: isi,
        ),
      ),
    );
  }
}
