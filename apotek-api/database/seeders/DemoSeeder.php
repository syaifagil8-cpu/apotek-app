<?php

namespace Database\Seeders;

use App\Enums\StatusPesanan;
use App\Models\{Produk, User};
use App\Services\{PembayaranService, PesananService};
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\DB;

/**
 * Data demo: pesanan selesai selama 7 hari terakhir, dibuat lewat service asli
 * (stok, mutasi, dan pembayaran konsisten), lalu tanggalnya dimundurkan.
 * Jalankan: php artisan db:seed --class=DemoSeeder
 */
class DemoSeeder extends Seeder
{
    public function run(): void
    {
        $admin = User::where('email', 'admin@apotek.test')->firstOrFail();

        $pelanggan = collect([
            ['Andi Pratama', 'andi@apotek.test'],
            ['Rina Salsabila', 'rina@apotek.test'],
            ['Dewi Anggraini', 'dewi@apotek.test'],
            ['Siti Pelanggan', 'pelanggan@apotek.test'],
        ])->map(fn ($p) => User::firstOrCreate(
            ['email' => $p[1]],
            ['nama' => $p[0], 'password' => 'password', 'role' => 'PELANGGAN']
        ));

        $pesananSvc = app(PesananService::class);
        $bayarSvc = app(PembayaranService::class);

        for ($hari = 6; $hari >= 0; $hari--) {
            for ($i = 0, $n = rand(2, 4); $i < $n; $i++) {
                $produk = Produk::aktif()->whereRaw('(stok - stok_reservasi) > 10')->get();
                if ($produk->isEmpty()) {
                    $this->command->warn('Stok produk tidak cukup untuk menambah data demo.');

                    return;
                }

                $items = $produk->shuffle()->take(rand(1, 2))
                    ->map(fn ($p) => ['produk_id' => $p->id, 'jumlah' => rand(1, 2)])
                    ->values()->all();

                $tunai = (bool) rand(0, 1);
                $pesanan = $pesananSvc->buat($pelanggan->random(), [
                    'metode_pemenuhan' => 'AMBIL',
                    'metode_pembayaran' => $tunai ? 'TUNAI' : 'QRIS',
                    'items' => $items,
                ]);
                $pb = $pesanan->pembayaran()->first();

                if ($tunai) {
                    $pesananSvc->ubahStatus($pesanan, StatusPesanan::DIPROSES, $admin);
                    $pesananSvc->ubahStatus($pesanan, StatusPesanan::SIAP_DIAMBIL, $admin);
                    $bayarSvc->konfirmasi($pb, $admin->id, (float) $pb->jumlah); // otomatis SELESAI
                } else {
                    $bayarSvc->konfirmasi($pb, null, (float) $pb->jumlah);        // otomatis DIPROSES
                    $pesananSvc->ubahStatus($pesanan, StatusPesanan::SIAP_DIAMBIL, $admin);
                    $pesananSvc->ubahStatus($pesanan, StatusPesanan::SELESAI, $admin);
                }

                // Mundurkan waktu agar tersebar di 7 hari terakhir (hari ini: tidak melewati jam sekarang)
                $waktu = $hari === 0
                    ? now()->subMinutes(rand(0, now()->hour * 60 + now()->minute))
                    : now()->subDays($hari)->setTime(rand(8, 20), rand(0, 59));

                DB::table('pesanan')->where('id', $pesanan->id)->update([
                    'waktu_pesan' => $waktu, 'waktu_selesai' => $waktu, 'reservasi_kedaluwarsa_at' => $waktu,
                ]);
                DB::table('pembayaran')->where('pesanan_id', $pesanan->id)->update([
                    'created_at' => $waktu, 'waktu_bayar' => $waktu,
                ]);
                DB::table('mutasi_stok')->where('pesanan_id', $pesanan->id)->update(['created_at' => $waktu]);
            }
        }

        $this->command->info('Data demo 7 hari terakhir dibuat.');
    }
}