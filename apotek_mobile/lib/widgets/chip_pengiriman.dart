import 'package:flutter/material.dart';

import '../models/pesanan.dart';

class ChipPengiriman extends StatelessWidget {
  final String status;
  const ChipPengiriman({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    late final String label;
    late final MaterialColor warna;
    switch (status) {
      case 'DITUGASKAN':
        label = 'Ditugaskan';
        warna = Colors.orange;
        break;
      case 'DALAM_PENGIRIMAN':
        label = 'Dalam pengiriman';
        warna = Colors.indigo;
        break;
      case 'TERKIRIM':
        label = 'Terkirim';
        warna = Colors.green;
        break;
      case 'GAGAL':
        label = 'Gagal';
        warna = Colors.red;
        break;
      default:
        label = rapikan(status);
        warna = Colors.blueGrey;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: warna.shade50,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: warna.shade200),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: warna.shade800,
        ),
      ),
    );
  }
}