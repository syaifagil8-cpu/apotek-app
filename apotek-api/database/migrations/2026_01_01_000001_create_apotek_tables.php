<?php

use App\Enums\{JenisMutasi, MetodePembayaran, MetodePemenuhan, Peran, StatusPembayaran, StatusPengiriman, StatusPesanan};
use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('users', function (Blueprint $t) {
            $t->id();
            $t->string('nama');
            $t->string('email')->unique();
            $t->string('password');
            $t->string('no_telepon', 20)->nullable();
            $t->text('alamat')->nullable();
            $t->enum('role', Peran::values())->default(Peran::PELANGGAN->value);
            $t->timestamp('created_at')->useCurrent();
        });

        Schema::create('kategori', function (Blueprint $t) {
            $t->id();
            $t->string('nama_kategori')->unique();
            $t->text('deskripsi')->nullable();
            $t->boolean('aktif')->default(true);
        });

        Schema::create('produk', function (Blueprint $t) {
            $t->id();
            $t->foreignId('kategori_id')->constrained('kategori')->restrictOnDelete();
            $t->string('kode_produk', 50)->unique();
            $t->string('nama_produk');
            $t->text('deskripsi')->nullable();
            $t->decimal('harga', 12, 2);
            $t->unsignedInteger('stok')->default(0);
            // TAMBAHAN dari ERD: stok yang ditahan oleh pesanan yang belum lunas/diproses
            $t->unsignedInteger('stok_reservasi')->default(0);
            $t->string('satuan', 30);
            $t->boolean('aktif')->default(true);
            $t->timestamps();
            $t->index('nama_produk');
        });

        Schema::create('pesanan', function (Blueprint $t) {
            $t->id();
            $t->foreignId('user_id')->constrained('users')->restrictOnDelete();
            $t->string('nomor_pesanan', 30)->unique();
            $t->enum('metode_pemenuhan', MetodePemenuhan::values());
            $t->enum('metode_pembayaran', MetodePembayaran::values());
            $t->text('alamat_pengiriman')->nullable();
            $t->decimal('total', 14, 2);
            $t->enum('status_pesanan', StatusPesanan::values())->default(StatusPesanan::MENUNGGU_KONFIRMASI->value);
            $t->timestamp('waktu_pesan')->useCurrent();
            $t->timestamp('waktu_selesai')->nullable();
            // TAMBAHAN dari ERD: reservasi stok & penanda stok sudah dikurangi (anti pengurangan ganda)
            $t->boolean('reservasi_aktif')->default(false);
            $t->timestamp('reservasi_kedaluwarsa_at')->nullable();
            $t->timestamp('stok_dikurangi_at')->nullable();
            $t->index(['user_id', 'waktu_pesan']);
            $t->index('status_pesanan');
            $t->index(['reservasi_aktif', 'reservasi_kedaluwarsa_at']);
        });

        Schema::create('detail_pesanan', function (Blueprint $t) {
            $t->id();
            $t->foreignId('pesanan_id')->constrained('pesanan')->cascadeOnDelete();
            $t->foreignId('produk_id')->constrained('produk')->restrictOnDelete();
            $t->unsignedInteger('jumlah');
            $t->decimal('harga_satuan', 12, 2);
            $t->decimal('subtotal', 14, 2);
        });

        Schema::create('pembayaran', function (Blueprint $t) {
            $t->id();
            $t->foreignId('pesanan_id')->constrained('pesanan')->restrictOnDelete();
            $t->string('metode', 10);
            $t->decimal('jumlah', 14, 2);
            $t->enum('status_pembayaran', StatusPembayaran::values())->default(StatusPembayaran::MENUNGGU->value);
            $t->string('referensi_pembayaran')->nullable()->unique();
            $t->timestamp('waktu_bayar')->nullable();
            $t->timestamp('created_at')->useCurrent();
            $t->index('status_pembayaran');
        });

        Schema::create('pengiriman', function (Blueprint $t) {
            $t->id();
            $t->foreignId('pesanan_id')->unique()->constrained('pesanan')->restrictOnDelete();
            $t->foreignId('karyawan_id')->nullable()->constrained('users')->nullOnDelete();
            $t->text('alamat_pengiriman');
            $t->enum('status_pengiriman', StatusPengiriman::values())->default(StatusPengiriman::MENUNGGU_PENUGASAN->value);
            $t->timestamp('waktu_ditugaskan')->nullable();
            $t->timestamp('waktu_kirim')->nullable();
            $t->timestamp('waktu_sampai')->nullable();
            $t->index(['karyawan_id', 'status_pengiriman']);
        });

        Schema::create('mutasi_stok', function (Blueprint $t) {
            $t->id();
            $t->foreignId('produk_id')->constrained('produk')->restrictOnDelete();
            $t->foreignId('user_id')->nullable()->constrained('users')->nullOnDelete(); // null = proses sistem
            $t->foreignId('pesanan_id')->nullable()->constrained('pesanan')->nullOnDelete();
            $t->enum('jenis_mutasi', JenisMutasi::values());
            $t->integer('jumlah'); // bertanda: + menambah, - mengurangi
            $t->integer('stok_sebelum');
            $t->integer('stok_sesudah');
            $t->text('keterangan')->nullable();
            $t->timestamp('created_at')->useCurrent();
            $t->index(['pesanan_id', 'jenis_mutasi']);
        });
    }

    public function down(): void
    {
        foreach (['mutasi_stok', 'pengiriman', 'pembayaran', 'detail_pesanan', 'pesanan', 'produk', 'kategori', 'users'] as $t) {
            Schema::dropIfExists($t);
        }
    }
};
