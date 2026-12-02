<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Produk;
use Illuminate\Http\Request;

class ProdukController extends Controller
{
    // KF-03, KF-04
    public function index(Request $r)
    {
        $like = fn (string $v) => '%' . addcslashes($v, '%_\\') . '%';

        return Produk::with('kategori:id,nama_kategori')
            ->aktif()
            ->whereHas('kategori', fn ($k) => $k->where('aktif', true))
            ->when($r->query('q'), fn ($q, $v) => $q->where('nama_produk', 'like', $like($v)))
            ->when($r->query('kategori_id'), fn ($q, $v) => $q->where('kategori_id', $v))
            ->orderBy('nama_produk')
            ->paginate(20);
    }

    // KF-05
    public function show(Produk $produk)
    {
        abort_unless($produk->aktif, 404);

        return $produk->load('kategori:id,nama_kategori');
    }
}
