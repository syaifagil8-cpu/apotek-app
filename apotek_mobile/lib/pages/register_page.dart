import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../state/auth_state.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _form = GlobalKey<FormState>();
  final _nama = TextEditingController();
  final _email = TextEditingController();
  final _telepon = TextEditingController();
  final _alamat = TextEditingController();
  final _password = TextEditingController();
  final _ulang = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_nama, _email, _telepon, _alamat, _password, _ulang]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _daftar() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await context.read<AuthState>().daftar(
            nama: _nama.text.trim(),
            email: _email.text.trim(),
            password: _password.text,
            telepon: _telepon.text.trim(),
            alamat: _alamat.text.trim(),
          );
      // Sesi sudah aktif; tutup halaman ini supaya gerbang utama terlihat.
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.detail);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String? _wajib(String? v, String label) =>
      (v == null || v.trim().isEmpty) ? '$label wajib diisi' : null;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Daftar akun')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_error != null)
                      Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.red.shade200),
                        ),
                        child: Text(_error!,
                            style: TextStyle(color: Colors.red.shade900)),
                      ),
                    _field(_nama, 'Nama lengkap',
                        validator: (v) => _wajib(v, 'Nama')),
                    _field(_email, 'Email',
                        tipe: TextInputType.emailAddress,
                        validator: (v) => _wajib(v, 'Email')),
                    _field(_telepon, 'No. HP (opsional)',
                        tipe: TextInputType.phone),
                    _field(_alamat, 'Alamat (opsional)', baris: 2),
                    _field(_password, 'Password', sembunyi: true,
                        validator: (v) {
                      if (v == null || v.isEmpty) return 'Password wajib diisi';
                      if (v.length < 8) return 'Minimal 8 karakter';
                      return null;
                    }),
                    _field(_ulang, 'Ulangi password', sembunyi: true,
                        validator: (v) => v != _password.text
                            ? 'Password tidak sama'
                            : null),
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: _loading ? null : _daftar,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: _loading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Text('Daftar'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _field(
    TextEditingController c,
    String label, {
    TextInputType? tipe,
    bool sembunyi = false,
    int baris = 1,
    String? Function(String?)? validator,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: c,
          keyboardType: tipe,
          obscureText: sembunyi,
          maxLines: baris,
          validator: validator,
          decoration: InputDecoration(
            labelText: label,
            border: const OutlineInputBorder(),
          ),
        ),
      );
}