import '../core/api_client.dart';
import '../core/token_store.dart';
import '../models/app_user.dart';

class AuthService {
  /// Mengambil token dan data user dari respons login/registrasi,
  /// apa pun pembungkusnya.
  static ({String? token, Map<String, dynamic>? user}) _baca(dynamic res) {
    if (res is! Map) return (token: null, user: null);
    Map<String, dynamic> m = Map<String, dynamic>.from(res);
    final inner = m['data'];
    if (inner is Map) {
      m = {...m, ...Map<String, dynamic>.from(inner)};
    }
    final token = (m['token'] ?? m['access_token'] ?? m['plainTextToken'])
        ?.toString();
    final u = m['user'] ?? m['pengguna'] ?? m['profil'];
    return (token: token, user: u is Map ? Map<String, dynamic>.from(u) : null);
  }

  static Never _tidakDikenali(dynamic res) {
    final kunci = res is Map ? res.keys.join(', ') : '${res.runtimeType}';
    throw ApiException(
      'Bentuk respons tidak dikenali (kunci: $kunci). Kirim contoh JSON-nya ke Claude.',
    );
  }

  static Future<AppUser> login(String email, String password) async {
    final res = await ApiClient.instance.post(
      '/login',
      body: {'email': email, 'password': password},
    );
    final b = _baca(res);
    if (b.token == null) _tidakDikenali(res);
    await TokenStore.save(b.token!);
    // Pakai user dari respons login kalau ada, kalau tidak ambil /profil.
    return b.user != null ? AppUser.fromJson(b.user!) : await profil();
  }

  static Future<AppUser> ubahProfil({
    required String nama,
    String? telepon,
    String? alamat,
  }) async {
    String? bersih(String? v) =>
        (v == null || v.trim().isEmpty) ? null : v.trim();

    await ApiClient.instance.put(
      '/profil',
      body: {
        'nama': nama.trim(),
        'no_telepon': bersih(telepon),
        'alamat': bersih(alamat),
      },
    );
    // Ambil ulang supaya yang tampil adalah data yang benar-benar tersimpan.
    return profil();
  }

    static Future<void> gantiPassword({
    required String lama,
    required String baru,
  }) async {
    await ApiClient.instance.put('/profil', body: {
      'password_lama': lama,
      'password': baru,
      'password_confirmation': baru,
    });
  }

  /// Field bernama beda-beda antar proyek, jadi beberapa alias dikirim
  /// sekaligus (kunci yang tidak dikenal diabaikan Laravel).
  static Future<AppUser> register({
    required String nama,
    required String email,
    required String password,
    String? telepon,
    String? alamat,
  }) async {
    final res = await ApiClient.instance.post(
      '/register',
      body: {
        'nama': nama,
        'email': email,
        'password': password,
        'password_confirmation': password,
        if (telepon != null && telepon.isNotEmpty) 'no_telepon': telepon,
        if (alamat != null && alamat.isNotEmpty) 'alamat': alamat,
      },
    );
    final b = _baca(res);
    if (b.token != null) {
      await TokenStore.save(b.token!);
      return b.user != null ? AppUser.fromJson(b.user!) : await profil();
    }
    // Registrasi tidak mengembalikan token: langsung login.
    return login(email, password);
  }

  static Future<AppUser> profil() async {
    final res = await ApiClient.instance.get('/profil');
    Map<String, dynamic> m = res is Map
        ? Map<String, dynamic>.from(res)
        : <String, dynamic>{};
    final inner = m['data'] ?? m['user'];
    if (inner is Map) m = Map<String, dynamic>.from(inner);
    return AppUser.fromJson(m);
  }

  static Future<void> logout() async {
    try {
      await ApiClient.instance.post('/logout');
    } on ApiException {
      // Tidak masalah kalau gagal; token lokal tetap dihapus.
    }
    await TokenStore.clear();
  }
}
