<?php

namespace App\Enums;

enum Peran: string
{
    use Concerns\HasValues;

    case PELANGGAN = 'PELANGGAN';
    case ADMIN = 'ADMIN';
    case KARYAWAN = 'KARYAWAN';
}
