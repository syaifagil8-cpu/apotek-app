import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/auth_state.dart';

/// Mengembalikan true kalau pengguna sudah masuk. Kalau belum (tamu),
/// menampilkan ajakan masuk dan mengembalikan false.
Future<bool> pastikanMasuk(BuildContext context) async {
  final auth = context.read<AuthState>();
  if (auth.sudahMasuk) return true;

  final masuk = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Masuk dulu, ya'),
      content: const Text(
        'Masuk atau daftar untuk memesan dan melihat pesananmu.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Nanti'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Masuk'),
        ),
      ],
    ),
  );
  if (masuk == true) auth.akhiriTamu();
  return false;
}
