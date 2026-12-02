<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Casts\Attribute;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class Produk extends Model
{
    protected $table = 'produk';
    protected $fillable = ['kategori_id', 'kode_produk', 'nama_produk', 'deskripsi', 'harga', 'stok', 'stok_reservasi', 'satuan', 'aktif'];
    protected $casts = ['harga' => 'decimal:2', 'aktif' => 'boolean'];
    protected $appends = ['stok_tersedia'];

    public function kategori(): BelongsTo
    {
        return $this->belongsTo(Kategori::class, 'kategori_id');
    }

    /** Stok yang masih bisa dipesan = stok fisik - stok yang sedang direservasi. */
    protected function stokTersedia(): Attribute
{
    return Attribute::get(fn () => isset($this->attributes['stok'], $this->attributes['stok_reservasi'])
        ? max(0, (int) $this->stok - (int) $this->stok_reservasi)
        : null);
}

    public function scopeAktif($q)
    {
        return $q->where('aktif', true);
    }

    public function scopeStokMenipis($q)
    {
        return $q->where('aktif', true)
            ->whereRaw('(stok - stok_reservasi) <= ?', [config('apotek.batas_stok_minimum')]);
    }
}
