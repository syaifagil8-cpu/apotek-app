<?php

namespace App\Http\Controllers\Api;

use App\Enums\{MetodePembayaran, Peran, StatusPengiriman};
use App\Http\Controllers\Controller;
use App\Models\{Pembayaran, Pengiriman};
use App\Services\{PembayaranService, PengirimanService};
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

class PengirimanController extends Controller
{
    public function __construct(private PengirimanService $svc) {}

    // Tugas pengantaran aktif milik karyawan yang login
    public function saya(Request $r)
    {
        return Pengiriman::with([
                'pesanan:id,nomor_pesanan,user_id,total,ongkir,metode_pembayaran,status_pesanan',
                'pesanan.user:id,nama,no_telepon',
                'pesanan.detail.produk:id,nama_produk,satuan',
                'pesanan.pembayaran:id,pesanan_id,metode,jumlah,status_pembayaran',
            ])
            ->where('karyawan_id', $r->user()->id)
            ->whereIn('status_pengiriman', [StatusPengiriman::DITUGASKAN->value, StatusPengiriman::DALAM_PENGIRIMAN->value])
            ->latest('id')
            ->get();
    }

    // Riwayat tugas yang sudah selesai (TERKIRIM) atau gagal
    public function riwayat(Request $r)
    {
        return Pengiriman::with([
                'pesanan:id,nomor_pesanan,user_id,total,metode_pembayaran,status_pesanan',
                'pesanan.user:id,nama',
            ])
            ->where('karyawan_id', $r->user()->id)
            ->whereIn('status_pengiriman', [StatusPengiriman::TERKIRIM->value, StatusPengiriman::GAGAL->value])
            ->latest('id')
            ->paginate(20);
    }

    // KF-27
    public function ubahStatus(Request $r, Pengiriman $pengiriman)
    {
        $d = $r->validate([
            'status' => ['required', Rule::in([
                StatusPengiriman::DALAM_PENGIRIMAN->value,
                StatusPengiriman::TERKIRIM->value,
                StatusPengiriman::GAGAL->value,
            ])],
        ]);

        return $this->svc->ubahStatus($pengiriman, StatusPengiriman::from($d['status']), $r->user());
    }

    // Kurir menerima uang tunai (COD) dari pelanggan. Idempoten, stok terpotong sekali.
    public function terimaTunai(Request $r, Pengiriman $pengiriman, PembayaranService $pembayaran)
    {
        $user = $r->user();

        if ($user->role === Peran::KARYAWAN) {
            abort_unless($pengiriman->karyawan_id === $user->id, 403, 'Pengiriman ini bukan tugas Anda.');
        }
        abort_unless(
            in_array($pengiriman->status_pengiriman, [StatusPengiriman::DALAM_PENGIRIMAN, StatusPengiriman::TERKIRIM], true),
            422,
            'Uang tunai hanya dapat diterima saat pesanan dalam pengiriman atau sudah terkirim.'
        );

        $d = $r->validate(['jumlah_diterima' => 'required|numeric|min:0']);

        $pb = Pembayaran::where('pesanan_id', $pengiriman->pesanan_id)
            ->where('metode', MetodePembayaran::TUNAI->value)
            ->first();
        abort_unless($pb, 422, 'Pesanan ini tidak menggunakan pembayaran tunai.');

        return $pembayaran
            ->konfirmasi($pb, $user->id, (float) $d['jumlah_diterima'])
            ->load('pesanan:id,nomor_pesanan,status_pesanan');
    }
}
