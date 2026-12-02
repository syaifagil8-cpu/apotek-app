<?php

namespace App\Services;

use App\Enums\{MetodePembayaran, Peran, StatusPesanan};
use App\Models\{Pesanan, User};
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;

/**
 * Penjualan langsung di kasir: pesanan dibuat, dibayar, stok dipotong, dan diselesaikan
 * dalam SATU transaksi. Memakai ulang PesananService & PembayaranService, jadi aturan
 * stok, mutasi, dan anti-potong-ganda sama persis dengan pesanan online.
 */
class PenjualanLangsungService
{
    public function __construct(private PesananService $pesanan, private PembayaranService $pembayaran) {}

    public function jual(User $kasir, array $data): Pesanan
    {
        $bayar = MetodePembayaran::from($data['metode_pembayaran']);

        $pembeli = !empty($data['pelanggan_id'])
            ? User::where('role', Peran::PELANGGAN->value)->findOrFail($data['pelanggan_id'])
            : $this->pelangganUmum();

        return DB::transaction(function () use ($kasir, $data, $bayar, $pembeli) {
            $p = $this->pesanan->buat($pembeli, [
                'metode_pemenuhan' => 'AMBIL',
                'metode_pembayaran' => $bayar->value,
                'items' => $data['items'],
            ]);

            if ($bayar === MetodePembayaran::TUNAI && (float) $data['uang_diterima'] + 0.009 < (float) $p->total) {
                // Melempar error di dalam transaksi → seluruh pesanan & reservasi dibatalkan (rollback)
                throw ValidationException::withMessages([
                    'uang_diterima' => "Uang diterima kurang dari total ({$p->total}).",
                ]);
            }

            $pb = $p->pembayaran()->first();

            if ($bayar === MetodePembayaran::TUNAI) {
                $this->pesanan->ubahStatus($p, StatusPesanan::DIPROSES, $kasir);
                $this->pesanan->ubahStatus($p, StatusPesanan::SIAP_DIAMBIL, $kasir);
                $this->pembayaran->konfirmasi($pb, $kasir->id, (float) $pb->jumlah); // otomatis SELESAI
            } else {
                $this->pembayaran->konfirmasi($pb, $kasir->id, (float) $pb->jumlah); // otomatis DIPROSES
                $this->pesanan->ubahStatus($p, StatusPesanan::SIAP_DIAMBIL, $kasir);
                $this->pesanan->ubahStatus($p, StatusPesanan::SELESAI, $kasir);
            }

            return Pesanan::findOrFail($p->id);
        });
    }

    /** Akun sistem untuk pembeli tanpa akun. Password acak, jadi tidak bisa dipakai login. */
    private function pelangganUmum(): User
    {
        return User::firstOrCreate(
            ['email' => 'umum@apotek.local'],
            ['nama' => 'Pelanggan Umum', 'password' => Str::random(40), 'role' => Peran::PELANGGAN]
        );
    }
}