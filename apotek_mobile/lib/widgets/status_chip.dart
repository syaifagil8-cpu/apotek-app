import 'package:flutter/material.dart';

import '../models/pesanan.dart';

({String label, MaterialColor warna}) infoStatus(String s) {
  switch (s) {
    case 'MENUNGGU_KONFIRMASI':
      return (label: 'Menunggu konfirmasi', warna: Colors.orange);
    case 'DIPROSES':
      return (label: 'Diproses', warna: Colors.blue);
    case 'DALAM_PENGIRIMAN':
      return (label: 'Sedang diantar', warna: Colors.teal);
    case 'SELESAI':
      return (label: 'Selesai', warna: Colors.green);
    case 'DIBATALKAN':
      return (label: 'Dibatalkan', warna: Colors.red);
    default:
      return (label: rapikan(s), warna: Colors.blueGrey);
  }
}

class StatusChip extends StatelessWidget {
  final String status;
  const StatusChip({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final i = infoStatus(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: i.warna.shade50,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: i.warna.shade200),
      ),
      child: Text(
        i.label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: i.warna.shade800,
        ),
      ),
    );
  }
}
