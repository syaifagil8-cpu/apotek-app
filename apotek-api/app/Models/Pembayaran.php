<?php

namespace App\Models;

use App\Enums\{MetodePembayaran, StatusPembayaran};
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class Pembayaran extends Model
{
    public const UPDATED_AT = null;

    protected $table = 'pembayaran';
    protected $fillable = ['pesanan_id', 'metode', 'jumlah', 'status_pembayaran', 'referensi_pembayaran', 'waktu_bayar'];

    protected function casts(): array
    {
        return [
            'metode' => MetodePembayaran::class,
            'status_pembayaran' => StatusPembayaran::class,
            'jumlah' => 'decimal:2',
            'waktu_bayar' => 'datetime',
        ];
    }

    public function pesanan(): BelongsTo { return $this->belongsTo(Pesanan::class, 'pesanan_id'); }
}
