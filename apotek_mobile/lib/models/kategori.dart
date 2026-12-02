class Kategori {
  final int id;
  final String nama;
  final bool aktif;

  Kategori({required this.id, required this.nama, required this.aktif});

  factory Kategori.fromJson(Map<String, dynamic> j) => Kategori(
        id: (j['id'] as num).toInt(),
        nama: '${j['nama_kategori'] ?? ''}',
        aktif: j['aktif'] != false,
      );
}