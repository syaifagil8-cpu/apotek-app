<?php

namespace App\Models;

use App\Enums\{MetodePembayaran, MetodePemenuhan, StatusPembayaran, StatusPesanan};
use Illuminate\Database\Eloquent\Casts\Attribute;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\{BelongsTo, HasMany, HasOne};

class Pesanan extends Model
{
    public const CREATED_AT = 'waktu_pesan';
    public const UPDATED_AT = null;

    protected $table = 'pesanan';
    protected $fillable = [
        'user_id', 'nomor_pesanan', 'metode_pemenuhan', 'metode_pembayaran', 'alamat_pengiriman',
        'ongkir', 'total', 'status_pesanan', 'waktu_selesai', 'reservasi_aktif', 'reservasi_kedaluwarsa_at', 'stok_dikurangi_at',
        'ongkir' => 'decimal:2',
        'total' => 'decimal:2',
    ];

    protected $appends = ['instruksi_pembayaran'];

    protected function casts(): array
    {
        return [
            'metode_pemenuhan' => MetodePemenuhan::class,
            'metode_pembayaran' => MetodePembayaran::class,
            'status_pesanan' => StatusPesanan::class,
            'total' => 'decimal:2',
            'reservasi_aktif' => 'boolean',
            'waktu_pesan' => 'datetime',
            'waktu_selesai' => 'datetime',
            'reservasi_kedaluwarsa_at' => 'datetime',
            'stok_dikurangi_at' => 'datetime',
        ];
    }

    public function user(): BelongsTo { return $this->belongsTo(User::class, 'user_id'); }
    public function detail(): HasMany { return $this->hasMany(DetailPesanan::class, 'pesanan_id'); }
    public function pembayaran(): HasMany { return $this->hasMany(Pembayaran::class, 'pesanan_id'); }
    public function pengiriman(): HasOne { return $this->hasOne(Pengiriman::class, 'pesanan_id'); }

    public function sudahDibayar(): bool
    {
        return $this->pembayaran()->where('status_pembayaran', StatusPembayaran::BERHASIL->value)->exists();
    }

    /** KF-15: instruksi QRIS (hanya jika relasi pembayaran dimuat & masih menunggu). */
    protected function instruksiPembayaran(): Attribute
    {
        return Attribute::get(function () {
            if ($this->metode_pembayaran !== MetodePembayaran::QRIS || !$this->relationLoaded('pembayaran')) {
                return null;
            }
            $pb = $this->pembayaran->last();
            if (!$pb || $pb->status_pembayaran !== StatusPembayaran::MENUNGGU) {
                return null;
            }
            return [
                'referensi' => $pb->referensi_pembayaran,
                'jumlah' => $pb->jumlah,
                'batas_waktu' => $this->reservasi_kedaluwarsa_at,
                'petunjuk' => config('apotek.qris.instruksi'),
                'gambar_qris' => config('apotek.qris.gambar_url'),
            ];
        });
    }
}
