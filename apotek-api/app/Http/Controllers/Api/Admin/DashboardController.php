<?php

namespace App\Http\Controllers\Api\Admin;

use App\Enums\{MetodePemenuhan, StatusPembayaran, StatusPengiriman, StatusPesanan};
use App\Http\Controllers\Controller;
use App\Models\{Pembayaran, Pesanan, Produk};
use Illuminate\Support\Facades\DB;

class DashboardController extends Controller
{
    public function __invoke()
    {
        $hitung = fn (StatusPesanan $s) => Pesanan::where('status_pesanan', $s->value)->count();

        $hariIni = DB::table('pembayaran')
            ->join('pesanan', 'pesanan.id', '=', 'pembayaran.pesanan_id')
            ->where('pembayaran.status_pembayaran', StatusPembayaran::BERHASIL->value)
            ->where('pesanan.status_pesanan', '!=', StatusPesanan::DIBATALKAN->value)
            ->whereBetween('pembayaran.waktu_bayar', [now()->startOfDay(), now()->endOfDay()]);

        // Penjualan 7 hari terakhir (untuk grafik), hari tanpa penjualan diisi 0
        $perHari = DB::table('pembayaran')
            ->join('pesanan', 'pesanan.id', '=', 'pembayaran.pesanan_id')
            ->where('pembayaran.status_pembayaran', StatusPembayaran::BERHASIL->value)
            ->where('pesanan.status_pesanan', '!=', StatusPesanan::DIBATALKAN->value)
            ->where('pembayaran.waktu_bayar', '>=', now()->subDays(6)->startOfDay())
            ->selectRaw('DATE(pembayaran.waktu_bayar) as tanggal, SUM(pembayaran.jumlah) as total')
            ->groupBy('tanggal')
            ->pluck('total', 'tanggal');

        $seri = collect(range(6, 0))->map(function ($i) use ($perHari) {
            $t = now()->subDays($i)->toDateString();

            return ['tanggal' => $t, 'total' => (float) $perHari->get($t, 0)];
        })->values();

        return [
            'pesanan' => [
                'menunggu_konfirmasi' => $hitung(StatusPesanan::MENUNGGU_KONFIRMASI),
                'diproses' => $hitung(StatusPesanan::DIPROSES),
                'siap_diambil' => $hitung(StatusPesanan::SIAP_DIAMBIL),
                'dalam_pengiriman' => $hitung(StatusPesanan::DALAM_PENGIRIMAN),
            ],
            // Pesanan antar yang sudah diproses tapi belum/gagal ditugaskan ke kurir
            'perlu_ditugaskan' => Pesanan::where('status_pesanan', StatusPesanan::DIPROSES->value)
                ->where('metode_pemenuhan', MetodePemenuhan::ANTAR->value)
                ->whereHas('pengiriman', fn ($q) => $q->whereIn('status_pengiriman', [
                    StatusPengiriman::MENUNGGU_PENUGASAN->value,
                    StatusPengiriman::GAGAL->value,
                ]))->count(),
            'tunai_menunggu_dibayar' => Pembayaran::where('metode', 'TUNAI')
                ->where('status_pembayaran', StatusPembayaran::MENUNGGU->value)
                ->whereHas('pesanan', fn ($q) => $q->where('status_pesanan', '!=', StatusPesanan::DIBATALKAN->value))
                ->count(),
            'stok_menipis' => [
                'batas' => config('apotek.batas_stok_minimum'),
                'jumlah' => Produk::stokMenipis()->count(),
                'produk' => Produk::stokMenipis()
                    ->orderByRaw('(stok - stok_reservasi)')
                    ->limit(5)
                    ->get(['id', 'nama_produk', 'stok', 'stok_reservasi']),
            ],
            'penjualan_7_hari' => $seri,
            'penjualan_hari_ini' => [
                'total' => (float) (clone $hariIni)->sum('pembayaran.jumlah'),
                'jumlah_pesanan' => (clone $hariIni)->distinct()->count('pembayaran.pesanan_id'),
            ],
        ];
    }
}