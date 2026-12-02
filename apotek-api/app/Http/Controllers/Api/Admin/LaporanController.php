<?php

namespace App\Http\Controllers\Api\Admin;

use App\Enums\{StatusPembayaran, StatusPengiriman, StatusPesanan};
use App\Http\Controllers\Controller;
use Illuminate\Http\Request;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;

/**
 * Laporan dibuat dari pesanan + pembayaran BERHASIL (tabel transaksi terpisah belum perlu untuk MVP).
 * Penjualan dihitung berdasarkan waktu pembayaran berhasil, dan pesanan dibatalkan tidak ikut dihitung.
 */
class LaporanController extends Controller
{
    private const EMAIL_UMUM = 'umum@apotek.local';

    // KF-29
    public function harian(Request $r)
    {
        $d = $r->validate(['tanggal' => 'nullable|date']);
        $t = Carbon::parse($d['tanggal'] ?? today());

        return $this->ringkasan($t->copy()->startOfDay(), $t->copy()->endOfDay());
    }

    // KF-40
    public function bulanan(Request $r)
    {
        $d = $r->validate(['bulan' => 'nullable|date_format:Y-m']);
        $t = Carbon::createFromFormat('Y-m-d', ($d['bulan'] ?? now()->format('Y-m')) . '-01');

        return $this->ringkasan($t->copy()->startOfMonth(), $t->copy()->endOfMonth());
    }

    // KF-41: periode bebas
    public function rentang(Request $r)
    {
        [$dari, $sampai] = $this->periode($r);

        return $this->ringkasan($dari, $sampai);
    }

    /** Penjualan per produk & per kategori, serta produk yang tidak laku. */
    public function produk(Request $r)
    {
        [$dari, $sampai] = $this->periode($r);

        $base = $this->dasar($dari, $sampai)
            ->join('detail_pesanan', 'detail_pesanan.pesanan_id', '=', 'pesanan.id')
            ->join('produk', 'produk.id', '=', 'detail_pesanan.produk_id')
            ->join('kategori', 'kategori.id', '=', 'produk.kategori_id');

        $produk = (clone $base)
            ->select(
                'produk.id', 'produk.kode_produk', 'produk.nama_produk', 'kategori.nama_kategori',
                DB::raw('SUM(detail_pesanan.jumlah) as terjual'),
                DB::raw('SUM(detail_pesanan.subtotal) as omzet'),
                DB::raw('COUNT(DISTINCT pesanan.id) as jumlah_pesanan')
            )
            ->groupBy('produk.id', 'produk.kode_produk', 'produk.nama_produk', 'kategori.nama_kategori')
            ->orderByDesc('omzet')
            ->get();

        $kategori = (clone $base)
            ->select(
                'kategori.id', 'kategori.nama_kategori',
                DB::raw('SUM(detail_pesanan.jumlah) as terjual'),
                DB::raw('SUM(detail_pesanan.subtotal) as omzet')
            )
            ->groupBy('kategori.id', 'kategori.nama_kategori')
            ->orderByDesc('omzet')
            ->get();

        $tidakLaku = DB::table('produk')
            ->where('aktif', true)
            ->whereNotIn('id', $produk->pluck('id'))
            ->orderBy('nama_produk')
            ->get(['id', 'kode_produk', 'nama_produk', 'stok']);

        return [
            'periode' => $this->label($dari, $sampai),
            'produk' => $produk,
            'per_kategori' => $kategori,
            'tidak_laku' => $tidakLaku,
        ];
    }

    /** Kapan toko paling ramai: per jam dan per hari dalam seminggu. */
    public function waktu(Request $r)
    {
        [$dari, $sampai] = $this->periode($r);
        $base = $this->dasar($dari, $sampai);

        $perJam = (clone $base)
            ->selectRaw('HOUR(pembayaran.waktu_bayar) as jam, SUM(pembayaran.jumlah) as total, COUNT(DISTINCT pembayaran.pesanan_id) as jumlah_pesanan')
            ->groupBy('jam')
            ->get()
            ->keyBy('jam');

        $jam = collect(range(0, 23))->map(fn ($j) => [
            'jam' => $j,
            'total' => (float) ($perJam->get($j)->total ?? 0),
            'jumlah_pesanan' => (int) ($perJam->get($j)->jumlah_pesanan ?? 0),
        ])->values();

        // DAYOFWEEK: 1 = Minggu ... 7 = Sabtu
        $perHari = (clone $base)
            ->selectRaw('DAYOFWEEK(pembayaran.waktu_bayar) as dow, SUM(pembayaran.jumlah) as total, COUNT(DISTINCT pembayaran.pesanan_id) as jumlah_pesanan')
            ->groupBy('dow')
            ->get()
            ->keyBy('dow');

        $nama = [2 => 'Senin', 3 => 'Selasa', 4 => 'Rabu', 5 => 'Kamis', 6 => 'Jumat', 7 => 'Sabtu', 1 => 'Minggu'];
        $hari = collect($nama)->map(fn ($n, $dow) => [
            'hari' => $n,
            'total' => (float) ($perHari->get($dow)->total ?? 0),
            'jumlah_pesanan' => (int) ($perHari->get($dow)->jumlah_pesanan ?? 0),
        ])->values();

        return ['periode' => $this->label($dari, $sampai), 'per_jam' => $jam, 'per_hari_minggu' => $hari];
    }

    /** Pelanggan teratas, penjualan Pelanggan Umum (toko), dan kinerja kurir. */
    public function pelanggan(Request $r)
    {
        [$dari, $sampai] = $this->periode($r);
        $base = $this->dasar($dari, $sampai)->join('users', 'users.id', '=', 'pesanan.user_id');

        $teratas = (clone $base)
            ->where('users.email', '!=', self::EMAIL_UMUM)
            ->select(
                'users.id', 'users.nama',
                DB::raw('COUNT(DISTINCT pesanan.id) as jumlah_pesanan'),
                DB::raw('SUM(pembayaran.jumlah) as total')
            )
            ->groupBy('users.id', 'users.nama')
            ->orderByDesc('total')
            ->limit(10)
            ->get();

        $umum = (clone $base)
            ->where('users.email', self::EMAIL_UMUM)
            ->select(
                DB::raw('COUNT(DISTINCT pesanan.id) as jumlah_pesanan'),
                DB::raw('COALESCE(SUM(pembayaran.jumlah), 0) as total')
            )
            ->first();

        $kurir = DB::table('pengiriman')
            ->join('pesanan', 'pesanan.id', '=', 'pengiriman.pesanan_id')
            ->join('users', 'users.id', '=', 'pengiriman.karyawan_id')
            ->where('pesanan.status_pesanan', '!=', StatusPesanan::DIBATALKAN->value)
            ->whereBetween('pesanan.waktu_pesan', [$dari, $sampai])
            ->select(
                'users.id', 'users.nama',
                DB::raw('COUNT(*) as jumlah_tugas'),
                DB::raw("SUM(pengiriman.status_pengiriman = '" . StatusPengiriman::TERKIRIM->value . "') as terkirim"),
                DB::raw("SUM(pengiriman.status_pengiriman = '" . StatusPengiriman::GAGAL->value . "') as gagal"),
                DB::raw("AVG(CASE WHEN pengiriman.status_pengiriman = '" . StatusPengiriman::TERKIRIM->value . "' THEN TIMESTAMPDIFF(MINUTE, pengiriman.waktu_kirim, pengiriman.waktu_sampai) END) as rata_menit")
            )
            ->groupBy('users.id', 'users.nama')
            ->orderByDesc('terkirim')
            ->get();

        return [
            'periode' => $this->label($dari, $sampai),
            'pelanggan_teratas' => $teratas,
            'pelanggan_umum' => $umum,
            'kurir' => $kurir,
        ];
    }

    /** Pergerakan stok per produk pada periode (dari tabel mutasi_stok). */
    public function stok(Request $r)
    {
        [$dari, $sampai] = $this->periode($r);

        $rows = DB::table('mutasi_stok')
            ->join('produk', 'produk.id', '=', 'mutasi_stok.produk_id')
            ->whereBetween('mutasi_stok.created_at', [$dari, $sampai])
            ->select(
                'produk.id', 'produk.kode_produk', 'produk.nama_produk', 'produk.satuan', 'produk.stok',
                DB::raw("COALESCE(SUM(CASE WHEN mutasi_stok.jenis_mutasi = 'MASUK' AND mutasi_stok.pesanan_id IS NULL THEN mutasi_stok.jumlah END), 0) as barang_masuk"),
                DB::raw("COALESCE(SUM(CASE WHEN mutasi_stok.jenis_mutasi = 'KELUAR' AND mutasi_stok.pesanan_id IS NOT NULL THEN -mutasi_stok.jumlah END), 0) as terjual"),
                DB::raw("COALESCE(SUM(CASE WHEN mutasi_stok.jenis_mutasi = 'MASUK' AND mutasi_stok.pesanan_id IS NOT NULL THEN mutasi_stok.jumlah END), 0) as dikembalikan"),
                DB::raw("COALESCE(SUM(CASE WHEN mutasi_stok.jenis_mutasi = 'KELUAR' AND mutasi_stok.pesanan_id IS NULL THEN -mutasi_stok.jumlah END), 0) as keluar_manual"),
                DB::raw("COALESCE(SUM(CASE WHEN mutasi_stok.jenis_mutasi = 'PENYESUAIAN' THEN mutasi_stok.jumlah END), 0) as penyesuaian")
            )
            ->groupBy('produk.id', 'produk.kode_produk', 'produk.nama_produk', 'produk.satuan', 'produk.stok')
            ->orderBy('produk.nama_produk')
            ->get();

        return ['periode' => $this->label($dari, $sampai), 'produk' => $rows];
    }

    /** Daftar rinci transaksi berhasil (maksimal 5000 baris). */
    public function transaksi(Request $r)
    {
        [$dari, $sampai] = $this->periode($r);

        $rows = $this->dasar($dari, $sampai)
            ->join('users', 'users.id', '=', 'pesanan.user_id')
            ->leftJoin('detail_pesanan', 'detail_pesanan.pesanan_id', '=', 'pesanan.id')
            ->leftJoin('produk', 'produk.id', '=', 'detail_pesanan.produk_id')
            ->select(
                'pesanan.nomor_pesanan', 'pembayaran.waktu_bayar', 'users.nama as pelanggan',
                'pesanan.metode_pemenuhan', 'pembayaran.metode as metode_pembayaran',
                'pesanan.status_pesanan', 'pembayaran.jumlah as total',
                DB::raw("GROUP_CONCAT(CONCAT(produk.nama_produk, ' x', detail_pesanan.jumlah) ORDER BY produk.nama_produk SEPARATOR '; ') as barang"),
                DB::raw('COALESCE(SUM(detail_pesanan.jumlah), 0) as jumlah_item')
            )
            ->groupBy(
                'pesanan.id', 'pesanan.nomor_pesanan', 'pembayaran.waktu_bayar', 'users.nama',
                'pesanan.metode_pemenuhan', 'pembayaran.metode', 'pesanan.status_pesanan', 'pembayaran.jumlah'
            )
            ->orderBy('pembayaran.waktu_bayar')
            ->limit(5000)
            ->get();

        return [
            'periode' => $this->label($dari, $sampai),
            'dibatasi' => $rows->count() >= 5000,
            'transaksi' => $rows,
        ];
    }

    /** Detail per item barang: satu baris untuk setiap produk pada setiap transaksi (maksimal 20000 baris). */
    public function detailItem(Request $r)
    {
        [$dari, $sampai] = $this->periode($r);

        $rows = $this->dasar($dari, $sampai)
            ->join('users', 'users.id', '=', 'pesanan.user_id')
            ->join('detail_pesanan', 'detail_pesanan.pesanan_id', '=', 'pesanan.id')
            ->join('produk', 'produk.id', '=', 'detail_pesanan.produk_id')
            ->join('kategori', 'kategori.id', '=', 'produk.kategori_id')
            ->select(
                'pembayaran.waktu_bayar', 'pesanan.nomor_pesanan', 'users.nama as pelanggan',
                'pesanan.metode_pemenuhan', 'pembayaran.metode as metode_pembayaran',
                'produk.kode_produk', 'produk.nama_produk', 'kategori.nama_kategori',
                'detail_pesanan.jumlah', 'detail_pesanan.harga_satuan', 'detail_pesanan.subtotal'
            )
            ->orderBy('pembayaran.waktu_bayar')
            ->orderBy('pesanan.nomor_pesanan')
            ->orderBy('produk.nama_produk')
            ->limit(20000)
            ->get();

        return [
            'periode' => $this->label($dari, $sampai),
            'dibatasi' => $rows->count() >= 20000,
            'item' => $rows,
        ];
    }

    // ================= Bantu =================
    private function periode(Request $r): array
    {
        $d = $r->validate(['dari' => 'required|date', 'sampai' => 'required|date|after_or_equal:dari']);
        $dari = Carbon::parse($d['dari'])->startOfDay();
        $sampai = Carbon::parse($d['sampai'])->endOfDay();

        abort_if($dari->diffInDays($sampai) > 366, 422, 'Rentang maksimal 366 hari.');

        return [$dari, $sampai];
    }

    private function label(Carbon $dari, Carbon $sampai): array
    {
        return ['dari' => $dari->toDateString(), 'sampai' => $sampai->toDateString()];
    }

    /** Pembayaran berhasil pada periode, dari pesanan yang tidak dibatalkan. */
    private function dasar(Carbon $dari, Carbon $sampai)
    {
        return DB::table('pembayaran')
            ->join('pesanan', 'pesanan.id', '=', 'pembayaran.pesanan_id')
            ->where('pembayaran.status_pembayaran', StatusPembayaran::BERHASIL->value)
            ->where('pesanan.status_pesanan', '!=', StatusPesanan::DIBATALKAN->value)
            ->whereBetween('pembayaran.waktu_bayar', [$dari, $sampai]);
    }

    private function ringkasan(Carbon $dari, Carbon $sampai): array
    {
        $base = $this->dasar($dari, $sampai);

        // Rincian per hari, hari tanpa penjualan diisi 0 (untuk grafik)
        $perHari = (clone $base)
            ->selectRaw(
                "DATE(pembayaran.waktu_bayar) as tanggal, SUM(pembayaran.jumlah) as total, COUNT(DISTINCT pembayaran.pesanan_id) as jumlah_pesanan, "
                . "COALESCE(SUM(CASE WHEN pembayaran.metode = 'TUNAI' THEN pembayaran.jumlah END), 0) as tunai, "
                . "COALESCE(SUM(CASE WHEN pembayaran.metode = 'QRIS' THEN pembayaran.jumlah END), 0) as qris"
            )
            ->groupBy('tanggal')
            ->get()
            ->keyBy('tanggal');

        $unitHari = (clone $base)
            ->join('detail_pesanan', 'detail_pesanan.pesanan_id', '=', 'pesanan.id')
            ->selectRaw('DATE(pembayaran.waktu_bayar) as tanggal, SUM(detail_pesanan.jumlah) as unit')
            ->groupBy('tanggal')
            ->pluck('unit', 'tanggal');

        $seri = [];
        for ($t = $dari->copy()->startOfDay(); $t->lte($sampai); $t->addDay()) {
            $k = $t->toDateString();
            $row = $perHari->get($k);
            $seri[] = [
                'tanggal' => $k,
                'total' => (float) ($row->total ?? 0),
                'jumlah_pesanan' => (int) ($row->jumlah_pesanan ?? 0),
                'unit_terjual' => (int) $unitHari->get($k, 0),
                'tunai' => (float) ($row->tunai ?? 0),
                'qris' => (float) ($row->qris ?? 0),
            ];
        }

        return [
            'periode' => $this->label($dari, $sampai),
            'per_hari' => $seri,
            'total_penjualan' => (float) (clone $base)->sum('pembayaran.jumlah'),
            'jumlah_pesanan' => (clone $base)->distinct()->count('pembayaran.pesanan_id'),
            'unit_terjual' => (int) (clone $base)
                ->join('detail_pesanan', 'detail_pesanan.pesanan_id', '=', 'pesanan.id')
                ->sum('detail_pesanan.jumlah'),
            'per_metode' => (clone $base)
                ->select('pembayaran.metode', DB::raw('COUNT(*) as jumlah_transaksi'), DB::raw('SUM(pembayaran.jumlah) as total'))
                ->groupBy('pembayaran.metode')->get(),
            'per_pemenuhan' => (clone $base)
                ->select('pesanan.metode_pemenuhan', DB::raw('COUNT(DISTINCT pesanan.id) as jumlah_pesanan'), DB::raw('SUM(pembayaran.jumlah) as total'))
                ->groupBy('pesanan.metode_pemenuhan')->get(),
            // Semua pesanan yang DIBUAT pada periode, per status (untuk tingkat pembatalan)
            'per_status' => DB::table('pesanan')
                ->whereBetween('waktu_pesan', [$dari, $sampai])
                ->select('status_pesanan', DB::raw('COUNT(*) as jumlah'), DB::raw('SUM(total) as nilai'))
                ->groupBy('status_pesanan')->get(),
            'produk_terlaris' => (clone $base)
                ->join('detail_pesanan', 'detail_pesanan.pesanan_id', '=', 'pesanan.id')
                ->join('produk', 'produk.id', '=', 'detail_pesanan.produk_id')
                ->select('produk.id', 'produk.nama_produk', DB::raw('SUM(detail_pesanan.jumlah) as terjual'), DB::raw('SUM(detail_pesanan.subtotal) as omzet'))
                ->groupBy('produk.id', 'produk.nama_produk')
                ->orderByDesc('terjual')->limit(10)->get(),
        ];
    }
}