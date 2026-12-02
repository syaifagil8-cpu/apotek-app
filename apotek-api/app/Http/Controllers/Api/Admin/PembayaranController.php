<?php

namespace App\Http\Controllers\Api\Admin;

use App\Enums\MetodePembayaran;
use App\Http\Controllers\Controller;
use App\Models\Pembayaran;
use App\Services\PembayaranService;
use Illuminate\Http\Request;

class PembayaranController extends Controller
{
    public function __construct(private PembayaranService $svc) {}

    // KF-37: riwayat transaksi
    public function index(Request $r)
    {
        $r->validate(['dari' => 'nullable|date', 'sampai' => 'nullable|date']);

        return Pembayaran::with('pesanan:id,nomor_pesanan,user_id,status_pesanan', 'pesanan.user:id,nama')
            ->when($r->query('status'), fn ($q, $v) => $q->where('status_pembayaran', $v))
            ->when($r->query('metode'), fn ($q, $v) => $q->where('metode', $v))
            ->when($r->query('dari'), fn ($q, $v) => $q->whereDate('created_at', '>=', $v))
            ->when($r->query('sampai'), fn ($q, $v) => $q->whereDate('created_at', '<=', $v))
            ->latest('id')
            ->paginate(30);
    }

    // KF-24: uang tunai sudah benar-benar diterima
    public function konfirmasiTunai(Request $r, Pembayaran $pembayaran)
    {
        abort_unless($pembayaran->metode === MetodePembayaran::TUNAI, 422, 'Endpoint ini hanya untuk pembayaran tunai. QRIS dikonfirmasi otomatis lewat webhook.');
        $d = $r->validate(['jumlah_diterima' => 'required|numeric|min:0']);

        return $this->svc->konfirmasi($pembayaran, $r->user()->id, (float) $d['jumlah_diterima'])->load('pesanan');
    }
}
