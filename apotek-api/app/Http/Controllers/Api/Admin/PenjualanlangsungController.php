<?php

namespace App\Http\Controllers\Api\Admin;

use App\Enums\MetodePembayaran;
use App\Http\Controllers\Controller;
use App\Services\PenjualanLangsungService;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

class PenjualanLangsungController extends Controller
{
    public function __construct(private PenjualanLangsungService $svc) {}

    public function store(Request $r)
    {
        $d = $r->validate([
            'metode_pembayaran' => ['required', Rule::enum(MetodePembayaran::class)],
            'uang_diterima' => 'required_if:metode_pembayaran,TUNAI|nullable|numeric|min:0',
            // Untuk QRIS, kasir wajib menyatakan sudah melihat pembayaran masuk
            'konfirmasi_qris' => 'accepted_if:metode_pembayaran,QRIS',
            'pelanggan_id' => 'nullable|integer|exists:users,id',
            'items' => 'required|array|min:1|max:50',
            'items.*.produk_id' => 'required|integer|exists:produk,id',
            'items.*.jumlah' => 'required|integer|min:1|max:1000',
        ]);

        $pesanan = $this->svc->jual($r->user(), $d);
        $pesanan->load(['user:id,nama', 'detail.produk:id,kode_produk,nama_produk,satuan', 'pembayaran']);

        $tunai = $pesanan->metode_pembayaran === MetodePembayaran::TUNAI;
        $uang = $tunai ? (float) $d['uang_diterima'] : null;

        return response()->json($pesanan->toArray() + [
            'uang_diterima' => $uang,
            'kembalian' => $tunai ? round($uang - (float) $pesanan->total, 2) : null,
        ], 201);
    }
}