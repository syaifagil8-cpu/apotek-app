<?php

namespace App\Services;

use App\Enums\{MetodePemenuhan, Peran, StatusPengiriman, StatusPesanan};
use App\Models\{Pengiriman, Pesanan, User};
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

class PengirimanService
{
    public function __construct(private PesananService $pesanan) {}

    /** KF-26: admin menugaskan karyawan. */
    public function tugaskan(Pesanan $pesanan, int $karyawanId): Pengiriman
    {
        return DB::transaction(function () use ($pesanan, $karyawanId) {
            $p = Pesanan::lockForUpdate()->findOrFail($pesanan->id);

            abort_unless($p->metode_pemenuhan === MetodePemenuhan::ANTAR, 422, 'Pesanan ini diambil di apotek, tidak memerlukan pengiriman.');
            abort_unless($p->status_pesanan === StatusPesanan::DIPROSES, 422, 'Pesanan harus berstatus DIPROSES sebelum ditugaskan.');

            $karyawan = User::where('role', Peran::KARYAWAN->value)->where('aktif', true)->find($karyawanId);
            if (!$karyawan) {
                throw ValidationException::withMessages(['karyawan_id' => 'Pengguna bukan karyawan aktif.']);
            }

            $pg = Pengiriman::where('pesanan_id', $p->id)->lockForUpdate()->firstOrFail();
            abort_unless(
                in_array($pg->status_pengiriman, [StatusPengiriman::MENUNGGU_PENUGASAN, StatusPengiriman::DITUGASKAN, StatusPengiriman::GAGAL], true),
                422,
                'Pengiriman sudah berjalan dan tidak dapat ditugaskan ulang.'
            );

            $pg->update([
                'karyawan_id' => $karyawan->id,
                'status_pengiriman' => StatusPengiriman::DITUGASKAN,
                'waktu_ditugaskan' => now(),
                'waktu_kirim' => null,
                'waktu_sampai' => null,
            ]);

            return $pg->load('karyawan:id,nama,no_telepon');
        });
    }

    /** KF-27: karyawan (miliknya sendiri) atau admin memperbarui status pengiriman. */
    public function ubahStatus(Pengiriman $pengiriman, StatusPengiriman $tujuan, User $oleh): Pengiriman
    {
        return DB::transaction(function () use ($pengiriman, $tujuan, $oleh) {
            $pg = Pengiriman::lockForUpdate()->findOrFail($pengiriman->id);
            $p = Pesanan::lockForUpdate()->findOrFail($pg->pesanan_id);

            if ($oleh->role === Peran::KARYAWAN) {
                abort_unless($pg->karyawan_id === $oleh->id, 403, 'Pengiriman ini bukan tugas Anda.');
            }

            $boleh = [
                StatusPengiriman::DITUGASKAN->value => [StatusPengiriman::DALAM_PENGIRIMAN],
                StatusPengiriman::DALAM_PENGIRIMAN->value => [StatusPengiriman::TERKIRIM, StatusPengiriman::GAGAL],
            ];
            abort_unless(
                in_array($tujuan, $boleh[$pg->status_pengiriman->value] ?? [], true),
                422,
                "Perubahan status {$pg->status_pengiriman->value} → {$tujuan->value} tidak diizinkan."
            );

            switch ($tujuan) {
                case StatusPengiriman::DALAM_PENGIRIMAN:
                    abort_unless($p->status_pesanan === StatusPesanan::DIPROSES, 422, 'Pesanan belum siap dikirim.');
                    $pg->update(['status_pengiriman' => $tujuan, 'waktu_kirim' => now()]);
                    $p->update(['status_pesanan' => StatusPesanan::DALAM_PENGIRIMAN]);
                    break;

                case StatusPengiriman::TERKIRIM:
                    $pg->update(['status_pengiriman' => $tujuan, 'waktu_sampai' => now()]);
                    // Tunai (COD) belum dicatat → tunggu admin mencatat pembayaran, lalu otomatis selesai
                    if ($p->sudahDibayar()) {
                        $this->pesanan->selesai($p);
                    }
                    break;

                case StatusPengiriman::GAGAL:
                    $pg->update(['status_pengiriman' => $tujuan]);
                    $p->update(['status_pesanan' => StatusPesanan::DIPROSES]); // agar bisa ditugaskan ulang
                    break;
            }

            return $pg->fresh();
        });
    }
}
