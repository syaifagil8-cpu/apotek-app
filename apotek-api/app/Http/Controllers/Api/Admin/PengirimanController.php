<?php

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Models\Pesanan;
use App\Services\PengirimanService;
use Illuminate\Http\Request;

class PengirimanController extends Controller
{
    public function __construct(private PengirimanService $svc) {}

    // KF-26
    public function tugaskan(Request $r, Pesanan $pesanan)
    {
        $d = $r->validate(['karyawan_id' => 'required|integer']);

        return $this->svc->tugaskan($pesanan, (int) $d['karyawan_id']);
    }
}
