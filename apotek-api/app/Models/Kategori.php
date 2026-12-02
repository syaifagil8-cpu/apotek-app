<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Kategori extends Model
{
    public $timestamps = false;
    protected $table = 'kategori';
    protected $fillable = ['nama_kategori', 'deskripsi', 'aktif'];
    protected $casts = ['aktif' => 'boolean'];

    public function produk(): HasMany
    {
        return $this->hasMany(Produk::class, 'kategori_id');
    }
}
