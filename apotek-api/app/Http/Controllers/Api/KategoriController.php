<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Kategori;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

class KategoriController extends Controller
{
    // Publik: kategori aktif
    public function index()
    {
        return Kategori::where('aktif', true)->orderBy('nama_kategori')->get();
    }

    // ===== Admin (KF-19) =====
    public function semua()
    {
        return Kategori::withCount('produk')->orderBy('nama_kategori')->get();
    }

    public function store(Request $r)
    {
        $d = $r->validate([
            'nama_kategori' => 'required|string|max:255|unique:kategori,nama_kategori',
            'deskripsi' => 'nullable|string',
            'aktif' => 'sometimes|boolean',
        ]);

        return response()->json(Kategori::create($d), 201);
    }

    public function update(Request $r, Kategori $kategori)
    {
        $d = $r->validate([
            'nama_kategori' => ['sometimes', 'required', 'string', 'max:255', Rule::unique('kategori', 'nama_kategori')->ignore($kategori->id)],
            'deskripsi' => 'nullable|string',
            'aktif' => 'sometimes|boolean',
        ]);
        $kategori->update($d);

        return $kategori->fresh();
    }

    public function destroy(Kategori $kategori)
    {
        $kategori->update(['aktif' => false]);

        return response()->json(['message' => 'Kategori dinonaktifkan.']);
    }
}
