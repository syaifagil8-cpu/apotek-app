String? _s(dynamic v) {
  final t = '${v ?? ''}'.trim();
  return t.isEmpty ? null : t;
}

class AppUser {
  final int id;
  final String nama;
  final String email;
  final String role;
  final String? telepon;
  final String? alamat;

  AppUser({
    required this.id,
    required this.nama,
    required this.email,
    required this.role,
    this.telepon,
    this.alamat,
  });

  bool get isKaryawan => role == 'KARYAWAN';
  bool get isAdmin => role == 'ADMIN';
  bool get isPelanggan => role == 'PELANGGAN';

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
        id: j['id'] is num ? (j['id'] as num).toInt() : 0,
        nama: '${j['nama'] ?? j['name'] ?? ''}',
        email: '${j['email'] ?? ''}',
        role: '${j['role'] ?? j['peran'] ?? ''}'.toUpperCase(),
        telepon: _s(j['no_telepon'] ?? j['no_hp'] ?? j['telepon']),
        alamat: _s(j['alamat']),
      );
}