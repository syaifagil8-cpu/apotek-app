import 'package:flutter/material.dart';

import '../core/tema.dart';
import 'kurir_riwayat_page.dart';
import 'kurir_tugas_page.dart';
import 'profil_page.dart';

class KurirShell extends StatefulWidget {
  const KurirShell({super.key});

  @override
  State<KurirShell> createState() => _KurirShellState();
}

class _KurirShellState extends State<KurirShell> {
  int _i = 0;
  final _dibuka = <bool>[true, false, false];
  final _versi = <int>[0, 0, 0];

  void _pilih(int i) {
    setState(() {
      _i = i;
      _dibuka[i] = true;
      if (i == 1) _versi[1]++; // muat ulang riwayat agar tugas selesai terlihat
    });
  }

  Widget _halaman(int i) {
    switch (i) {
      case 0:
        return const KurirTugasPage();
      case 1:
        return const KurirRiwayatPage();
      default:
        return const ProfilPage();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _i,
        children: [
          for (var k = 0; k < 3; k++)
            _dibuka[k]
                ? KeyedSubtree(
                    key: ValueKey('kurir$k-${_versi[k]}'),
                    child: _halaman(k),
                  )
                : const SizedBox.shrink(),
        ],
      ),
      bottomNavigationBar: NavigationBarTheme(
        data: NavigationBarThemeData(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          indicatorColor: Colors.transparent,
          height: 64,
          labelTextStyle: WidgetStateProperty.resolveWith(
            (s) => TextStyle(
              fontSize: 11,
              fontWeight: s.contains(WidgetState.selected)
                  ? FontWeight.w700
                  : FontWeight.w500,
              color: s.contains(WidgetState.selected)
                  ? Warna.primer
                  : Warna.teksSamar,
            ),
          ),
          iconTheme: WidgetStateProperty.resolveWith(
            (s) => IconThemeData(
              size: 24,
              color: s.contains(WidgetState.selected)
                  ? Warna.primer
                  : Warna.teksSamar,
            ),
          ),
        ),
        child: NavigationBar(
          selectedIndex: _i,
          onDestinationSelected: _pilih,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.assignment_outlined),
              selectedIcon: Icon(Icons.assignment),
              label: 'Tugas',
            ),
            NavigationDestination(
              icon: Icon(Icons.history),
              selectedIcon: Icon(Icons.history),
              label: 'Riwayat',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Profil',
            ),
          ],
        ),
      ),
    );
  }
}
