import 'package:flutter/material.dart';

import '../core/tema.dart';

class PilFilter extends StatelessWidget {
  final String label;
  final bool aktif;
  final VoidCallback onTap;

  const PilFilter({
    super.key,
    required this.label,
    required this.aktif,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Center(
        child: Material(
          color: aktif ? Warna.primerTua : Colors.white,
          shape: StadiumBorder(
            side: BorderSide(color: aktif ? Warna.primerTua : Warna.garis),
          ),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: aktif ? Colors.white : Warna.teksSamar,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
