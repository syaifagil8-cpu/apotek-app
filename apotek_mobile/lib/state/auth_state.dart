import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../core/token_store.dart';
import '../models/app_user.dart';
import '../services/auth_service.dart';

enum AuthStatus { memuat, keluar, masuk }

class AuthState extends ChangeNotifier {
  AuthStatus status = AuthStatus.memuat;
  AppUser? user;

  /// Pesan di layar login, mis. "Sesi berakhir".
  String? pesanSesi;

  /// Galat jaringan saat memeriksa sesi awal (bukan 401).
  String? galatMulai;

  /// Pengunjung yang melihat produk tanpa masuk.
  bool modeTamu = false;

  bool get sudahMasuk => status == AuthStatus.masuk;

  AuthState() {
    ApiClient.instance.onUnauthorized = _tokenDitolak;
  }

  Future<void> mulai({bool awal = false}) async {
    galatMulai = null;
    status = AuthStatus.memuat;
    notifyListeners();

    // Saat aplikasi pertama dibuka, layar pembuka ditahan minimal sebentar
    // supaya sempat terlihat. Tombol "Coba lagi" tidak memakai penahan ini.
    final tahan = awal
        ? Future<void>.delayed(const Duration(milliseconds: 1800))
        : null;

    if (TokenStore.token == null) {
      await tahan;
      status = AuthStatus.keluar;
      notifyListeners();
      return;
    }
    try {
      user = await AuthService.profil();
      status = AuthStatus.masuk;
    } on ApiException catch (e) {
      if (e.status == 401) {
        await TokenStore.clear();
        status = AuthStatus.keluar;
      } else {
        galatMulai = e.detail;
      }
    }
    await tahan;
    notifyListeners();
  }

  void masukSebagaiTamu() {
    modeTamu = true;
    notifyListeners();
  }

  void akhiriTamu() {
    modeTamu = false;
    notifyListeners();
  }

  Future<void> masuk(String email, String password) async {
    final u = await AuthService.login(email, password);
    await _terima(u);
  }

  Future<void> daftar({
    required String nama,
    required String email,
    required String password,
    String? telepon,
    String? alamat,
  }) async {
    final u = await AuthService.register(
      nama: nama,
      email: email,
      password: password,
      telepon: telepon,
      alamat: alamat,
    );
    await _terima(u);
  }

  Future<void> perbaruiProfil({
    required String nama,
    String? telepon,
    String? alamat,
  }) async {
    user = await AuthService.ubahProfil(
      nama: nama,
      telepon: telepon,
      alamat: alamat,
    );
    notifyListeners();
  }

  Future<void> _terima(AppUser u) async {
    if (u.isAdmin) {
      await AuthService.logout();
      throw ApiException(
        'Akun admin dipakai di dashboard web, bukan di aplikasi ini.',
      );
    }
    user = u;
    pesanSesi = null;
    modeTamu = false;
    status = AuthStatus.masuk;
    notifyListeners();
  }

  Future<void> keluar() async {
    await AuthService.logout();
    user = null;
    pesanSesi = null;
    modeTamu = false;
    status = AuthStatus.keluar;
    notifyListeners();
  }

  /// Server menolak token: akun dinonaktifkan, token dicabut, atau kedaluwarsa.
  void _tokenDitolak() {
    if (status != AuthStatus.masuk) return;
    TokenStore.clear();
    user = null;
    pesanSesi = 'Sesi berakhir atau akun dinonaktifkan. Silakan masuk lagi.';
    status = AuthStatus.keluar;
    notifyListeners();
  }
}