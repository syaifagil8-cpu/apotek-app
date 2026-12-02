import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/tema.dart';
import 'core/token_store.dart';
import 'pages/kurir_shell.dart';
import 'pages/login_page.dart';
import 'pages/pelanggan_shell.dart';
import 'pages/splash_page.dart';
import 'state/auth_state.dart';
import 'state/cart_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await TokenStore.load();
  runApp(const ApotekApp());
}

class ApotekApp extends StatelessWidget {
  const ApotekApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthState()..mulai(awal: true)),
        ChangeNotifierProxyProvider<AuthState, CartState>(
          create: (_) => CartState(),
          update: (_, auth, cart) {
            cart!.sinkron(auth.user?.id);
            return cart;
          },
        ),
      ],
      child: MaterialApp(
        title: 'Apotek Dewi',
        debugShowCheckedModeBanner: false,
        theme: temaApotek(),
        home: const Gerbang(),
      ),
    );
  }
}

/// Memilih layar berdasarkan status sesi dan peran.
class Gerbang extends StatelessWidget {
  const Gerbang({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();
    switch (auth.status) {
      case AuthStatus.memuat:
        return const SplashPage();
      case AuthStatus.keluar:
        return auth.modeTamu ? const PelangganShell() : const LoginPage();
      case AuthStatus.masuk:
        return auth.user!.isKaryawan
            ? const KurirShell()
            : const PelangganShell();
    }
  }
}
