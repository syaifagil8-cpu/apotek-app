<?php

namespace App\Enums;

enum JenisMutasi: string
{
    use Concerns\HasValues;

    case MASUK = 'MASUK';
    case KELUAR = 'KELUAR';
    case PENYESUAIAN = 'PENYESUAIAN';
}
