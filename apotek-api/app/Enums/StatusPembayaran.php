<?php

namespace App\Enums;

enum StatusPembayaran: string
{
    use Concerns\HasValues;

    case MENUNGGU = 'MENUNGGU';
    case BERHASIL = 'BERHASIL';
    case GAGAL = 'GAGAL';
    case DIBATALKAN = 'DIBATALKAN';
}
