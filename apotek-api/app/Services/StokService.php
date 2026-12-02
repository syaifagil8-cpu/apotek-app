<?php

namespace App\Services;

use App\Enums\JenisMutasi;
use App\Models\{MutasiStok, Pesanan, Produk};
use Illuminate\Validation\ValidationException;

class StokService
{
    /**
     * Ubah stok fisik + catat mutasi. WAJIB dipanggil di dalam transaksi
     * dengan $produk yang sudah di-lock (lockForUpdate).
     * $delta bertanda: positif = menambah, negatif = mengurangi.
     */
    public function ubah(Produk $produk, JenisMutasi $jenis, int $delta, ?Pesanan $pesanan, ?int $userId, ?string $keterangan = null): MutasiStok
    {
        $sebelum = (int) $produk->stok;
        $sesudah = $sebelum + $delta;

        if ($sesudah < 0) {
            throw ValidationException::withMessages(['stok' => "Stok {$produk->nama_produk} tidak boleh negatif."]);
        }

        $produk->stok = $sesudah;
        $produk->save();

        return MutasiStok::create([
            'produk_id' => $produk->id,
            'user_id' => $userId,
            'pesanan_id' => $pesanan?->id,
            'jenis_mutasi' => $jenis,
            'jumlah' => $delta,
            'stok_sebelum' => $sebelum,
            'stok_sesudah' => $sesudah,
            'keterangan' => $keterangan,
        ]);
    }
}
