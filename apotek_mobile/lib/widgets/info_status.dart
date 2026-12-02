import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/tema.dart';
import '../models/pesanan.dart';

class InfoPesanan {
  final String judul;
  final String sub;
  final IconData ikon;
  final Color latar;
  final Color isi;

  const InfoPesanan(this.judul, this.sub, this.ikon, this.latar, this.isi);
}

InfoPesanan infoPesanan(Pesanan p) {
  const mint = Warna.mint;
  const mintIsi = Warna.primerTua;

  if (p.status == 'DIBATALKAN') {
    return const InfoPesanan(
      'Pesanan dibatalkan',
      'Pesanan ini sudah dibatalkan.',
      Icons.cancel_outlined,
      Color(0xFFFEE2E2),
      Color(0xFFB91C1C),
    );
  }
  if (p.status == 'SELESAI') {
    return const InfoPesanan(
      'Pesanan selesai',
      'Terima kasih sudah berbelanja di Apotek Dewi.',
      Icons.check_circle_outline,
      mint,
      mintIsi,
    );
  }
  if (p.perluBayarQris) {
    return InfoPesanan(
      'Menunggu pembayaran QRIS',
      p.kedaluwarsa != null
          ? 'Bayar sebelum ${jam(p.kedaluwarsa!)}'
          : 'Selesaikan pembayaran agar pesanan diproses.',
      Icons.qr_code_2,
      Warna.peringatanLatar,
      Warna.peringatanTeks,
    );
  }
  switch (p.status) {
    case 'DALAM_PENGIRIMAN':
      return const InfoPesanan(
        'Pesanan sedang diantar',
        'Kurir sedang menuju alamatmu.',
        Icons.local_shipping_outlined,
        mint,
        mintIsi,
      );
    case 'DIPROSES':
      return const InfoPesanan(
        'Pesanan sedang diproses',
        'Apotek sedang menyiapkan pesananmu.',
        Icons.inventory_2_outlined,
        mint,
        mintIsi,
      );
    case 'MENUNGGU_KONFIRMASI':
      return const InfoPesanan(
        'Menunggu konfirmasi',
        'Pesananmu akan segera diproses apotek.',
        Icons.hourglass_empty,
        mint,
        mintIsi,
      );
    default:
      return InfoPesanan(
        rapikan(p.status),
        '',
        Icons.info_outline,
        mint,
        mintIsi,
      );
  }
}