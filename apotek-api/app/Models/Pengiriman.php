<?php

namespace App\Models;

use App\Enums\StatusPengiriman;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class Pengiriman extends Model
{
    public $timestamps = false;
    protected $table = 'pengiriman';
    protected $fillable = [
        'pesanan_id', 'karyawan_id', 'alamat_pengiriman', 'status_pengiriman',
        'waktu_ditugaskan', 'waktu_kirim', 'waktu_sampai',
    ];

    protected function casts(): array
    {
        return [
            'status_pengiriman' => StatusPengiriman::class,
            'waktu_ditugaskan' => 'datetime',
            'waktu_kirim' => 'datetime',
            'waktu_sampai' => 'datetime',
        ];
    }

    public function pesanan(): BelongsTo { return $this->belongsTo(Pesanan::class, 'pesanan_id'); }
    public function karyawan(): BelongsTo { return $this->belongsTo(User::class, 'karyawan_id'); }
}
