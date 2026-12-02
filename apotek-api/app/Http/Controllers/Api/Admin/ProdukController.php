<?php

namespace App\Http\Controllers\Api\Admin;

use App\Enums\JenisMutasi;
use App\Http\Controllers\Controller;
use App\Models\{MutasiStok, Produk};
use App\Services\StokService;
use Illuminate\Http\Request;
use Illuminate\Support\Arr;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\Rule;
use Illuminate\Validation\ValidationException;

class ProdukController extends Controller
{
    public function __construct(private StokService $stok) {}

    // KF-18, KF-39 (?stok_menipis=1)
    public function index(Request $r)
    {
        return Produk::with('kategori:id,nama_kategori')
            ->when($r->query('q'), fn ($q, $v) => $q->where(fn ($w) => $w
                ->where('nama_produk', 'like', "%{$v}%")->orWhere('kode_produk', 'like', "%{$v}%")))
            ->when($r->query('kategori_id'), fn ($q, $v) => $q->where('kategori_id', $v))
            ->when($r->has('aktif'), fn ($q) => $q->where('aktif', $r->boolean('aktif')))
            ->when($r->boolean('stok_menipis'), fn ($q) => $q->stokMenipis())
            ->orderBy('nama_produk')
            ->paginate(20);
    }

    public function store(Request $r)
    {
        $d = $r->validate([
            'kategori_id' => 'required|integer|exists:kategori,id',
            'kode_produk' => 'required|string|max:50|unique:produk,kode_produk',
            'nama_produk' => 'required|string|max:255',
            'deskripsi' => 'nullable|string',
            'harga' => 'required|numeric|min:0',
            'stok' => 'nullable|integer|min:0',
            'satuan' => 'required|string|max:30',
            'aktif' => 'sometimes|boolean',
        ]);

        return DB::transaction(function () use ($d, $r) {
            $produk = Produk::create(Arr::except($d, ['stok']));
            if (($d['stok'] ?? 0) > 0) {
                $this->stok->ubah($produk, JenisMutasi::MASUK, (int) $d['stok'], null, $r->user()->id, 'Stok awal');
            }

            return response()->json($produk->fresh('kategori'), 201);
        });
    }

    // Harga baru hanya berlaku untuk pesanan berikutnya (detail_pesanan menyimpan harga_satuan)
    public function update(Request $r, Produk $produk)
    {
        $d = $r->validate([
            'kategori_id' => 'sometimes|integer|exists:kategori,id',
            'kode_produk' => ['sometimes', 'string', 'max:50', Rule::unique('produk', 'kode_produk')->ignore($produk->id)],
            'nama_produk' => 'sometimes|string|max:255',
            'deskripsi' => 'nullable|string',
            'harga' => 'sometimes|numeric|min:0',
            'satuan' => 'sometimes|string|max:30',
            'aktif' => 'sometimes|boolean',
        ]);
        $produk->update($d);

        return $produk->fresh('kategori');
    }

    // Produk tidak dihapus, hanya dinonaktifkan
    public function destroy(Produk $produk)
    {
        $produk->update(['aktif' => false]);

        return response()->json(['message' => 'Produk dinonaktifkan.']);
    }

    // KF-20, KF-33
    public function sesuaikanStok(Request $r, Produk $produk)
    {
        $d = $r->validate([
            'jenis' => ['required', Rule::enum(JenisMutasi::class)],
            'jumlah' => 'required_unless:jenis,PENYESUAIAN|nullable|integer|min:1',
            'stok_baru' => 'required_if:jenis,PENYESUAIAN|nullable|integer|min:0',
            'keterangan' => 'nullable|string|max:500',
        ]);

        return DB::transaction(function () use ($d, $r, $produk) {
            $p = Produk::lockForUpdate()->findOrFail($produk->id);
            $jenis = JenisMutasi::from($d['jenis']);

            $delta = match ($jenis) {
                JenisMutasi::MASUK => (int) $d['jumlah'],
                JenisMutasi::KELUAR => -(int) $d['jumlah'],
                JenisMutasi::PENYESUAIAN => (int) $d['stok_baru'] - $p->stok,
            };

            if ($p->stok + $delta < $p->stok_reservasi) {
                throw ValidationException::withMessages([
                    'jumlah' => "Stok tidak boleh di bawah jumlah yang sedang direservasi ({$p->stok_reservasi}).",
                ]);
            }

            $this->stok->ubah($p, $jenis, $delta, null, $r->user()->id, $d['keterangan'] ?? null);

            return $p->fresh();
        });
    }

    // Riwayat mutasi stok
    public function mutasi(Request $r)
    {
        return MutasiStok::with(['produk:id,kode_produk,nama_produk', 'user:id,nama'])
            ->when($r->query('produk_id'), fn ($q, $v) => $q->where('produk_id', $v))
            ->when($r->query('jenis'), fn ($q, $v) => $q->where('jenis_mutasi', $v))
            ->latest('id')
            ->paginate(30);
    }
}
