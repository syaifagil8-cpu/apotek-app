import 'package:flutter/material.dart';

import '../core/tema.dart';

class KemasanProduk extends StatelessWidget {
  final String nama;
  final int seed; // mis. id kategori, menentukan warna strip
  final double tinggi;

  const KemasanProduk({
    super.key,
    required this.nama,
    required this.seed,
    this.tinggi = 92,
  });

  static const _warna = [
    Color(0xFF14A58E),
    Color(0xFFD9972B),
    Color(0xFF6E9E87),
    Color(0xFF7B8FB3),
  ];

  @override
  Widget build(BuildContext context) {
    final strip = _warna[seed.abs() % _warna.length];
    final skala = tinggi / 92;
    final pendek = nama.trim().split(' ').first;

    return Container(
      height: tinggi,
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFFF1F7F5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Center(
        child: FractionallySizedBox(
          widthFactor: 0.72,
          heightFactor: 0.62,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(6),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x14000000),
                  blurRadius: 4,
                  offset: Offset(0, 1),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(height: 6 * skala, color: strip),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    8 * skala,
                    5 * skala,
                    8 * skala,
                    0,
                  ),
                  child: Text(
                    'APOTEK DEWI',
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 5.5 * skala,
                      fontWeight: FontWeight.w700,
                      color: strip,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    8 * skala,
                    2 * skala,
                    8 * skala,
                    0,
                  ),
                  child: Text(
                    pendek,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12 * skala,
                      fontWeight: FontWeight.w800,
                      color: Warna.teks,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
