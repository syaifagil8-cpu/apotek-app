<?php

namespace App\Services;

use App\Enums\{MetodePembayaran, MetodePemenuhan, StatusPembayaran, StatusPengiriman, StatusPesanan};
use App\Models\{Pembayaran, Pesanan};
use Illuminate\Support\Facades\DB;

class PembayaranService
{
    public function __construct(private PesananService $pesanan) {}

    /**
     * KF-24, KF-25, KF-36: konfirmasi pembayaran berhasil (tunai oleh admin / QRIS dari webhook).
     * Idempoten: pemanggilan berulang mengembalikan hasil yang sama tanpa memotong stok lagi.
     */
    public function konfirmasi(Pembayaran $pembayaran, ?int $userId, float $jumlahDiterima): Pembayaran
    {
        return DB::transaction(function () use ($pembayaran, $userId, $jumlahDiterima) {
            $pesanan = Pesanan::lockForUpdate()->findOrFail($pembayaran->pesanan_id);
            $pb = Pembayaran::lockForUpdate()->findOrFail($pembayaran->id);

            if ($pb->status_pembayaran === StatusPembayaran::BERHASIL) {
                return $pb;
            }

            abort_if($pesanan->status_pesanan === StatusPesanan::DIBATALKAN, 409, 'Pesanan sudah dibatalkan atau kedaluwarsa.');
            abort_if(abs($jumlahDiterima - (float) $pb->jumlah) > 0.009, 422, "Nominal tidak sesuai (seharusnya {$pb->jumlah}).");

            $this->pesanan->kurangiStok($pesanan, $userId);

            $pb->update(['status_pembayaran' => StatusPembayaran::BERHASIL, 'waktu_bayar' => now()]);

            if ($pesanan->metode_pembayaran === MetodePembayaran::QRIS && $pesanan->status_pesanan === StatusPesanan::MENUNGGU_KONFIRMASI) {
                $pesanan->update(['status_pesanan' => StatusPesanan::DIPROSES]);
            } elseif (
                ($pesanan->status_pesanan === StatusPesanan::SIAP_DIAMBIL && $pesanan->metode_pemenuhan === MetodePemenuhan::AMBIL)
                || ($pesanan->status_pesanan === StatusPesanan::DALAM_PENGIRIMAN
                    && $pesanan->pengiriman?->status_pengiriman === StatusPengiriman::TERKIRIM)
            ) {
                // Tunai dibayar saat ambil / saat barang sampai → pesanan langsung selesai
                $this->pesanan->selesai($pesanan);
            }

            return $pb;
        });
    }

    /** Pembayaran QRIS gagal: tandai gagal dan batalkan pesanan (lepas reservasi). */
    public function gagal(Pembayaran $pembayaran): Pembayaran
    {
        return DB::transaction(function () use ($pembayaran) {
            $pb = Pembayaran::lockForUpdate()->findOrFail($pembayaran->id);

            if ($pb->status_pembayaran === StatusPembayaran::MENUNGGU) {
                $pb->update(['status_pembayaran' => StatusPembayaran::GAGAL]);
                $this->pesanan->batalkan($pb->pesanan, null, 'Pembayaran gagal');
            }

            return $pb;
        });
    }
}
