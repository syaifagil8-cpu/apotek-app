<?php

namespace App\Http\Controllers\Api;

use App\Enums\{MetodePembayaran, MetodePemenuhan, StatusPesanan};
use App\Http\Controllers\Controller;
use App\Models\Pesanan;
use App\Services\PesananService;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

class PesananController extends Controller
{
    public function __construct(private PesananService $svc) {}

    private const RELASI = ['detail.produk:id,kode_produk,nama_produk,satuan', 'pembayaran', 'pengiriman.karyawan:id,nama,no_telepon'];

    // KF-08: keranjang disimpan di aplikasi mobile; endpoint ini memvalidasi stok & menghitung total
    public function validasi(Request $r)
    {
        return $this->svc->ringkas($this->validasiItems($r));
    }

    // KF-09, KF-10, KF-11, KF-12
    public function store(Request $r)
    {
        $d = $r->validate([
            'metode_pemenuhan' => ['required', Rule::enum(MetodePemenuhan::class)],
            'metode_pembayaran' => ['required', Rule::enum(MetodePembayaran::class)],
            'alamat_pengiriman' => ['required_if:metode_pemenuhan,ANTAR', 'nullable', 'string'],
            'items' => 'required|array|min:1|max:50',
            'items.*.produk_id' => 'required|integer|exists:produk,id',
            'items.*.jumlah' => 'required|integer|min:1|max:1000',
        ]);

        $pesanan = $this->svc->buat($r->user(), $d);

        return response()->json($pesanan->load(self::RELASI), 201);
    }

    // KF-13: riwayat
    public function index(Request $r)
    {
        return $r->user()->pesanan()
            ->with(['detail.produk:id,nama_produk,satuan', 'pembayaran', 'pengiriman:id,pesanan_id,status_pengiriman'])
            ->when($r->query('status'), fn ($q, $v) => $q->where('status_pesanan', $v))
            ->latest('waktu_pesan')
            ->paginate(15);
    }

    // KF-13, KF-15, KF-16
    public function show(Request $r, Pesanan $pesanan)
    {
        abort_unless($pesanan->user_id === $r->user()->id, 404);

        return $pesanan->load(self::RELASI);
    }

    // KF-46: pelanggan hanya boleh membatalkan sebelum diproses & sebelum dibayar
    public function batal(Request $r, Pesanan $pesanan)
    {
        abort_unless($pesanan->user_id === $r->user()->id, 404);
        abort_unless(
            $pesanan->status_pesanan === StatusPesanan::MENUNGGU_KONFIRMASI && !$pesanan->sudahDibayar(),
            422,
            'Pesanan sudah diproses atau dibayar. Silakan hubungi apotek untuk pembatalan.'
        );

        return $this->svc->batalkan($pesanan, $r->user(), 'Dibatalkan pelanggan')->load(self::RELASI);
    }

    private function validasiItems(Request $r): array
    {
        return $r->validate([
            'items' => 'required|array|min:1|max:50',
            'items.*.produk_id' => 'required|integer',
            'items.*.jumlah' => 'required|integer|min:1|max:1000',
        ])['items'];
    }
}
