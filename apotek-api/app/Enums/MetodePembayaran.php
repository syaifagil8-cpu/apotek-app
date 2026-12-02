<?php

namespace App\Enums;

enum MetodePembayaran: string
{
    use Concerns\HasValues;

    case QRIS = 'QRIS';
    case TUNAI = 'TUNAI';
}
