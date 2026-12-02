<?php

namespace App\Enums;

enum StatusPesanan: string
{
    use Concerns\HasValues;

    case MENUNGGU_KONFIRMASI = 'MENUNGGU_KONFIRMASI';
    case DIPROSES = 'DIPROSES';
    case SIAP_DIAMBIL = 'SIAP_DIAMBIL';
    case DALAM_PENGIRIMAN = 'DALAM_PENGIRIMAN';
    case SELESAI = 'SELESAI';
    case DIBATALKAN = 'DIBATALKAN';

    /** Status tujuan yang diizinkan dari status saat ini. */
    public function transisi(MetodePemenuhan $metode): array
    {
        return match ($this) {
            self::MENUNGGU_KONFIRMASI => [self::DIPROSES, self::DIBATALKAN],
            self::DIPROSES => [
                $metode === MetodePemenuhan::ANTAR ? self::DALAM_PENGIRIMAN : self::SIAP_DIAMBIL,
                self::DIBATALKAN,
            ],
            self::SIAP_DIAMBIL, self::DALAM_PENGIRIMAN => [self::SELESAI, self::DIBATALKAN],
            default => [],
        };
    }
}
