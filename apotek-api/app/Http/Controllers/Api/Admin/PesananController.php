<?php

namespace App\Http\Controllers\Api\Admin;

use App\Enums\{MetodePemenuhan, StatusPesanan};
use App\Http\Controllers\Controller;
use App\Models\Pesanan;
use App\Services\PesananService;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

class PesananController extends Controller
{
    public function __construct(private PesananService $svc) {}

    // KF-21
    public function index(Request $r)
    {
        $r->validate(['tanggal' => 'nullable|date']);

        return Pesanan::with(['user:id,nama,no_telepon', 'pembayaran', 'pengiriman:id,pesanan_id,karyawan_id,status_pengiriman'])
            ->when($r->query('status'), fn ($q, $v) => $q->where('status_pesanan', $v))
            ->when($r->query('metode_pemenuhan'), fn ($q, $v) => $q->where('metode_pemenuhan', $v))
            ->when($r->query('tanggal'), fn ($q, $v) => $q->whereDate('waktu_pesan', $v))
            ->when($r->query('q'), fn ($q, $v) => $q->where('nomor_pesanan', 'like', "%{$v}%"))
            ->latest('waktu_pesan')
            ->paginate(20);
    }

    // KF-21, KF-22
    public function show(Pesanan $pesanan)
    {
        return $pesanan->load(['user:id,nama,email,no_telepon', 'detail.produk:id,kode_produk,nama_produk,satuan', 'pembayaran', 'pengiriman.karyawan:id,nama,no_telepon']);
    }

    // KF-23 (juga dipakai untuk membatalkan: status=DIBATALKAN)
    public function ubahStatus(Request $r, Pesanan $pesanan)
    {
        $d = $r->validate([
            'status' => ['required', Rule::enum(StatusPesanan::class)],
            'alasan' => 'nullable|string|max:255',
        ]);

        return $this->svc
            ->ubahStatus($pesanan, StatusPesanan::from($d['status']), $r->user(), $d['alasan'] ?? null)
            ->load(['pembayaran', 'pengiriman']);
    }
}
