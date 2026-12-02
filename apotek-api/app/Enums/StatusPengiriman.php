<?php

namespace App\Enums;

enum StatusPengiriman: string
{
    use Concerns\HasValues;

    case MENUNGGU_PENUGASAN = 'MENUNGGU_PENUGASAN';
    case DITUGASKAN = 'DITUGASKAN';
    case DALAM_PENGIRIMAN = 'DALAM_PENGIRIMAN';
    case TERKIRIM = 'TERKIRIM';
    case GAGAL = 'GAGAL';
}
