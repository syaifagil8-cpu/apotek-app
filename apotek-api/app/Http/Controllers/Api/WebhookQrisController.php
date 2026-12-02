<?php

namespace App\Http\Controllers\Api;

use App\Enums\MetodePembayaran;
use App\Http\Controllers\Controller;
use App\Models\Pembayaran;
use App\Services\PembayaranService;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Log;
use Symfony\Component\HttpKernel\Exception\HttpException;

/**
 * Endpoint callback penyedia QRIS. Format di bawah generik (HMAC-SHA256 pada body, header X-Signature).
 * Sesuaikan verifikasi signature & nama field dengan penyedia yang dipakai (Midtrans/Xendit/dll).
 */
class WebhookQrisController extends Controller
{
    public function __invoke(Request $r, PembayaranService $svc)
    {
        $secret = config('apotek.qris.secret');
        abort_if(!$secret, 503, 'Webhook QRIS belum dikonfigurasi.');

        $ttd = hash_hmac('sha256', $r->getContent(), $secret);
        abort_unless(hash_equals($ttd, (string) $r->header('X-Signature')), 401, 'Signature tidak valid.');

        $d = $r->validate([
            'referensi' => 'required|string',
            'status' => 'required|in:BERHASIL,GAGAL',
            'jumlah' => 'required|numeric',
        ]);

        $pb = Pembayaran::where('referensi_pembayaran', $d['referensi'])
            ->where('metode', MetodePembayaran::QRIS->value)
            ->first();
        if (!$pb) {
            return response()->json(['message' => 'Referensi tidak dikenal.'], 404);
        }

        try {
            $d['status'] === 'BERHASIL'
                ? $svc->konfirmasi($pb, null, (float) $d['jumlah'])
                : $svc->gagal($pb);
        } catch (HttpException $e) {
            if ($e->getStatusCode() !== 409) {
                throw $e;
            }
            // Pesanan sudah dibatalkan/kedaluwarsa tetapi uang masuk → perlu refund manual. Balas 200 agar tidak di-retry.
            Log::warning('Pembayaran QRIS diterima untuk pesanan tidak aktif', $d);

            return response()->json(['status' => 'diabaikan']);
        }

        return response()->json(['status' => 'ok']);
    }
}
