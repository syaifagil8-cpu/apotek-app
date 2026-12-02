import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/tema.dart';
import '../state/auth_state.dart';
import '../widgets/kapsul_logo.dart';

class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) {
    final galat = context.watch<AuthState>().galatMulai;
    final putih = Colors.white;

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment(-1, -0.5),
            end: Alignment(1, 0.5),
            colors: [Warna.gradAtas, Warna.gradTengah, Warna.gradBawah],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const KapsulLogo(ukuran: 72, garis: Warna.gradTengah),
                        const SizedBox(height: 28),
                        Text(
                          'Apotek Dewi',
                          style: TextStyle(
                            color: putih,
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Obat & kebutuhan kesehatan,\ndiantar atau diambil',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: putih.withValues(alpha: 0.92),
                            fontSize: 15,
                            height: 1.4,
                          ),
                        ),
                        if (galat != null) ...[
                          const SizedBox(height: 28),
                          Text(
                            galat,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: putih),
                          ),
                          const SizedBox(height: 12),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: putih,
                              foregroundColor: Warna.primerTua,
                            ),
                            onPressed: () =>
                                context.read<AuthState>().mulai(),
                            child: const Text('Coba lagi'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 20),
                child: Text(
                  'APOTEK DEWI · KESEHATAN DALAM GENGGAMAN',
                  style: TextStyle(
                    color: putih.withValues(alpha: 0.8),
                    fontSize: 10,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}