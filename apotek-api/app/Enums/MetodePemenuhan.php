<?php

namespace App\Enums;

enum MetodePemenuhan: string
{
    use Concerns\HasValues;

    case ANTAR = 'ANTAR';
    case AMBIL = 'AMBIL';
}
