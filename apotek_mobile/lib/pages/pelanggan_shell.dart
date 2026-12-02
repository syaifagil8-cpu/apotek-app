import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/tema.dart';
import '../state/cart_state.dart';
import '../widgets/perlu_masuk.dart';
import 'beranda_page.dart';
import 'keranjang_page.dart';
import 'pesanan_saya_page.dart';
import 'profil_page.dart';

class PelangganShell extends StatefulWidget {
  const PelangganShell({super.key});

  @override
  State<PelangganShell> createState() => _PelangganShellState();
}

class _PelangganShellState extends State<PelangganShell> {
  int _i = 0;
  final _dibuka = <bool>[true, false, false, false];
  final _versi = <int>[0, 0, 0, 0];

  Future<void> _pilih(int i) async {
    // Hanya Beranda yang boleh dibuka tamu.
    if (i != 0 && !await pastikanMasuk(context)) return;
    if (!mounted) return;
    setState(() {
      _i = i;
      _dibuka[i] = true;
      if (i == 2) _versi[2]++; // muat ulang daftar pesanan
    });
  }

  Widget _halaman(int i) {
    switch (i) {
      case 0:
        return BerandaPage(onBukaProfil: () => _pilih(3));
      case 1:
        return KeranjangPage(onBelanja: () => _pilih(0));
      case 2:
        return PesananSayaPage(onKeranjang: () => _pilih(1));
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
          for (var k = 0; k < 4; k++)
            _dibuka[k]
                ? KeyedSubtree(
                    key: ValueKey('tab$k-${_versi[k]}'),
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
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Beranda',
            ),
            NavigationDestination(
              icon: Consumer<CartState>(
                builder: (_, cart, __) => Badge(
                  isLabelVisible: cart.jumlahTotal > 0,
                  label: Text('${cart.jumlahTotal}'),
                  child: const Icon(Icons.shopping_cart_outlined),
                ),
              ),
              selectedIcon: const Icon(Icons.shopping_cart),
              label: 'Keranjang',
            ),
            const NavigationDestination(
              icon: Icon(Icons.receipt_long_outlined),
              selectedIcon: Icon(Icons.receipt_long),
              label: 'Pesanan',
            ),
            const NavigationDestination(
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
