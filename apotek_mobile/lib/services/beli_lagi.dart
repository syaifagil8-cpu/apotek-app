import '../core/api_client.dart';
import '../models/pesanan.dart';
import '../state/cart_state.dart';
import 'produk_service.dart';

class BeliLagi {
  /// Memasukkan barang pesanan lama ke keranjang sesuai harga dan stok
  /// terbaru. Barang yang habis atau tidak ditemukan dilewati.
  static Future<({int masuk, int dilewati})> jalankan(
    CartState cart,
    List<ItemPesanan> items,
  ) async {
    var masuk = 0;
    var dilewati = 0;
    for (final it in items) {
      try {
        final p = await ProdukService.detail(it.produkId);
        final tersisa = p.stokTersedia - cart.jumlahDi(p.id);
        final jumlah = it.jumlah < tersisa ? it.jumlah : tersisa;
        if (jumlah > 0 && cart.tambah(p, jumlah: jumlah)) {
          masuk++;
        } else {
          dilewati++;
        }
      } on ApiException {
        dilewati++;
      }
    }
    return (masuk: masuk, dilewati: dilewati);
  }
}
