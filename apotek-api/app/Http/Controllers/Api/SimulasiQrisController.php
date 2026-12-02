<?php

namespace App\Http\Controllers\Api;

use App\Enums\MetodePembayaran;
use App\Http\Controllers\Controller;
use App\Models\Pesanan;
use App\Services\PembayaranService;
use Illuminate\Http\Request;

/**
 * Hanya untuk pengembangan: meniru callback penyedia QRIS.
 * Dimatikan otomatis di luar APP_ENV=local.
 */
class SimulasiQrisController extends Controller
{
    public function __invoke(Request $r, Pesanan $pesanan, PembayaranService $svc)
    {
        abort_unless(app()->environment('local'), 404);
        abort_unless($pesanan->user_id === $r->user()->id, 404);
        abort_unless(
            $pesanan->metode_pembayaran === MetodePembayaran::QRIS,
            422,
            'Ini bukan pesanan QRIS.'
        );

        $pb = $pesanan->pembayaran()->first();
        abort_unless($pb, 404, 'Data pembayaran tidak ditemukan.');

        $svc->konfirmasi($pb, null, (float) $pb->jumlah);

        return response()->json(['status' => 'ok']);
    }
}