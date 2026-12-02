<?php

namespace App\Models;

use App\Enums\JenisMutasi;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class MutasiStok extends Model
{
    public const UPDATED_AT = null;

    protected $table = 'mutasi_stok';
    protected $fillable = [
        'produk_id', 'user_id', 'pesanan_id', 'jenis_mutasi', 'jumlah', 'stok_sebelum', 'stok_sesudah', 'keterangan',
    ];

    protected function casts(): array
    {
        return ['jenis_mutasi' => JenisMutasi::class, 'created_at' => 'datetime'];
    }

    public function produk(): BelongsTo { return $this->belongsTo(Produk::class, 'produk_id'); }
    public function user(): BelongsTo { return $this->belongsTo(User::class, 'user_id'); }
    public function pesanan(): BelongsTo { return $this->belongsTo(Pesanan::class, 'pesanan_id'); }
}
