<?php

namespace Database\Seeders;

use App\Enums\Peran;
use App\Models\{Kategori, Produk, User};
use Illuminate\Database\Seeder;

class DatabaseSeeder extends Seeder
{
    public function run(): void
    {
        // GANTI password ini sebelum produksi!
        User::create(['nama' => 'Admin Apotek', 'email' => 'admin@apotek.test', 'password' => 'password', 'role' => Peran::ADMIN]);
        User::create(['nama' => 'Budi Kurir', 'email' => 'karyawan@apotek.test', 'password' => 'password', 'role' => Peran::KARYAWAN, 'no_telepon' => '081200000001']);
        User::create(['nama' => 'Siti Pelanggan', 'email' => 'pelanggan@apotek.test', 'password' => 'password', 'role' => Peran::PELANGGAN, 'no_telepon' => '081200000002', 'alamat' => 'Jl. Contoh No. 1, Bekasi']);

        $obat = Kategori::create(['nama_kategori' => 'Obat Bebas', 'deskripsi' => 'Obat tanpa resep dokter']);
        $vit = Kategori::create(['nama_kategori' => 'Vitamin & Suplemen']);
        $alat = Kategori::create(['nama_kategori' => 'Alat Kesehatan']);

        foreach ([
            [$obat, 'OBT-001', 'Paracetamol 500 mg', 'Strip 10 tablet', 5000, 100, 'strip'],
            [$obat, 'OBT-002', 'Antasida Doen', 'Strip 10 tablet kunyah', 3500, 80, 'strip'],
            [$vit, 'VIT-001', 'Vitamin C 500 mg', 'Botol 30 tablet', 28000, 40, 'botol'],
            [$alat, 'ALK-001', 'Masker Medis 3 Ply', 'Box 50 lembar', 25000, 30, 'box'],
            [$alat, 'ALK-002', 'Termometer Digital', 'Termometer digital', 45000, 5, 'pcs'],
        ] as [$kat, $kode, $nama, $desk, $harga, $stok, $satuan]) {
            Produk::create([
                'kategori_id' => $kat->id, 'kode_produk' => $kode, 'nama_produk' => $nama,
                'deskripsi' => $desk, 'harga' => $harga, 'stok' => $stok, 'satuan' => $satuan,
            ]);
        }
    }
}
