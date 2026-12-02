<?php

namespace App\Console\Commands;

use App\Enums\StatusPesanan;
use App\Models\Pesanan;
use App\Services\PesananService;
use Illuminate\Console\Command;
use Symfony\Component\HttpKernel\Exception\HttpException;

class KedaluwarsakanPesanan extends Command
{
    protected $signature = 'pesanan:kedaluwarsakan';
    protected $description = 'Batalkan pesanan yang reservasi stoknya kedaluwarsa dan lepaskan stok (KF-38).';

    public function handle(PesananService $svc): int
    {
        $ids = Pesanan::where('reservasi_aktif', true)
            ->whereNull('stok_dikurangi_at')
            ->where('reservasi_kedaluwarsa_at', '<', now())
            ->whereIn('status_pesanan', [
                StatusPesanan::MENUNGGU_KONFIRMASI->value,
                StatusPesanan::DIPROSES->value,
                StatusPesanan::SIAP_DIAMBIL->value,
            ])
            ->pluck('id');

        $n = 0;
        foreach ($ids as $id) {
            try {
                $svc->batalkan(Pesanan::findOrFail($id), null, 'Reservasi/pembayaran kedaluwarsa');
                $n++;
            } catch (HttpException $e) {
                $this->warn("Pesanan #{$id} dilewati: {$e->getMessage()}");
            }
        }

        $this->info("{$n} pesanan dibatalkan.");

        return self::SUCCESS;
    }
}
