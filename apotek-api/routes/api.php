<?php

use App\Http\Controllers\Api\Admin\{DashboardController, LaporanController, PembayaranController as AdminPembayaran, PengirimanController as AdminPengiriman, PenggunaController, PenjualanLangsungController, PesananController as AdminPesanan, ProdukController as AdminProduk};
use App\Http\Controllers\Api\{AuthController, KategoriController, PengirimanController, PesananController, ProdukController, SimulasiQrisController, WebhookQrisController};
use Illuminate\Support\Facades\Route;

// ---------- Publik ----------
Route::post('register', [AuthController::class, 'register'])->middleware('throttle:10,1');
Route::post('login', [AuthController::class, 'login'])->middleware('throttle:10,1');
Route::post('webhook/qris', WebhookQrisController::class);

Route::get('kategori', [KategoriController::class, 'index']);
Route::get('produk', [ProdukController::class, 'index']);
Route::get('produk/{produk}', [ProdukController::class, 'show']);

// ---------- Terautentikasi ----------
Route::middleware('auth:sanctum')->group(function () {
    Route::post('logout', [AuthController::class, 'logout']);
    Route::get('profil', [AuthController::class, 'profil']);
    Route::put('profil', [AuthController::class, 'updateProfil']);

    // Pelanggan (aplikasi mobile)
    Route::middleware('peran:PELANGGAN')->group(function () {
        Route::post('pesanan/{pesanan}/batal', [PesananController::class, 'batal']);
        Route::post('pesanan/{pesanan}/simulasi-bayar', SimulasiQrisController::class);
        Route::post('keranjang/validasi', [PesananController::class, 'validasi']);
        Route::get('pesanan', [PesananController::class, 'index']);
        Route::post('pesanan', [PesananController::class, 'store']);
        Route::get('pesanan/{pesanan}', [PesananController::class, 'show']);
        Route::post('pesanan/{pesanan}/batal', [PesananController::class, 'batal']);
    });

    // Karyawan & admin
    Route::middleware('peran:ADMIN,KARYAWAN')->group(function () {
        Route::get('pengiriman/saya', [PengirimanController::class, 'saya']);
        Route::get('pengiriman/riwayat', [PengirimanController::class, 'riwayat']);
        Route::patch('pengiriman/{pengiriman}/status', [PengirimanController::class, 'ubahStatus']);
        Route::post('pengiriman/{pengiriman}/terima-tunai', [PengirimanController::class, 'terimaTunai']);
    });

    // Admin (web dashboard)
    Route::prefix('admin')->middleware('peran:ADMIN')->group(function () {
        Route::get('dashboard', DashboardController::class);
        Route::post('penjualan-langsung', [PenjualanLangsungController::class, 'store']);
        Route::get('kategori', [KategoriController::class, 'semua']);
        Route::post('kategori', [KategoriController::class, 'store']);
        Route::put('kategori/{kategori}', [KategoriController::class, 'update']);
        Route::delete('kategori/{kategori}', [KategoriController::class, 'destroy']);

        Route::get('produk', [AdminProduk::class, 'index']);
        Route::post('produk', [AdminProduk::class, 'store']);
        Route::put('produk/{produk}', [AdminProduk::class, 'update']);
        Route::delete('produk/{produk}', [AdminProduk::class, 'destroy']);
        Route::post('produk/{produk}/stok', [AdminProduk::class, 'sesuaikanStok']);
        Route::get('mutasi-stok', [AdminProduk::class, 'mutasi']);

        Route::get('pesanan', [AdminPesanan::class, 'index']);
        Route::get('pesanan/{pesanan}', [AdminPesanan::class, 'show']);
        Route::patch('pesanan/{pesanan}/status', [AdminPesanan::class, 'ubahStatus']);
        Route::post('pesanan/{pesanan}/pengiriman/tugaskan', [AdminPengiriman::class, 'tugaskan']);

        Route::get('pembayaran', [AdminPembayaran::class, 'index']);
        Route::post('pembayaran/{pembayaran}/konfirmasi-tunai', [AdminPembayaran::class, 'konfirmasiTunai']);

        Route::get('laporan/harian', [LaporanController::class, 'harian']);
        Route::get('laporan/bulanan', [LaporanController::class, 'bulanan']);
        Route::get('laporan/rentang', [LaporanController::class, 'rentang']);
        Route::get('laporan/produk', [LaporanController::class, 'produk']);
        Route::get('laporan/waktu', [LaporanController::class, 'waktu']);
        Route::get('laporan/pelanggan', [LaporanController::class, 'pelanggan']);
        Route::get('laporan/stok', [LaporanController::class, 'stok']);
        Route::get('laporan/transaksi', [LaporanController::class, 'transaksi']);
        Route::get('laporan/detail-item', [LaporanController::class, 'detailItem']);

        Route::get('pengguna', [PenggunaController::class, 'index']);
        Route::post('pengguna', [PenggunaController::class, 'store']);
        Route::put('pengguna/{user}', [PenggunaController::class, 'update']);
        Route::patch('pengguna/{user}/aktif', [PenggunaController::class, 'ubahStatus']);
        Route::post('pengguna/{user}/reset-password', [PenggunaController::class, 'resetPassword']);
    });
});