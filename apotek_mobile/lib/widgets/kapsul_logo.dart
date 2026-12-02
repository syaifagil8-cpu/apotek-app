import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Logo kapsul obat: kapsul miring dengan garis pembagi di tengahnya.
class KapsulLogo extends StatelessWidget {
  final double ukuran;
  final Color warna;
  final Color garis;

  const KapsulLogo({
    super.key,
    this.ukuran = 64,
    this.warna = Colors.white,
    required this.garis,
  });

  @override
  Widget build(BuildContext context) {
    final tinggi = ukuran * 0.5;
    return SizedBox.square(
      dimension: ukuran,
      child: Center(
        child: Transform.rotate(
          angle: -math.pi / 4,
          child: SizedBox(
            width: ukuran,
            height: tinggi,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: warna,
                    borderRadius: BorderRadius.circular(tinggi),
                  ),
                ),
                Container(width: ukuran * 0.07, height: tinggi, color: garis),
              ],
            ),
          ),
        ),
      ),
    );
  }
}