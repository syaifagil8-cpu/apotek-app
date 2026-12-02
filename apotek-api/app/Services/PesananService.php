<?php

namespace App\Services;

use App\Enums\{JenisMutasi, MetodePembayaran, MetodePemenuhan, StatusPembayaran, StatusPengiriman, StatusPesanan};
use App\Models\{DetailPesanan, Pembayaran, Pengiriman, Pesanan, Produk, User};
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;

class PesananService
{
    public function __construct(private StokService $stok) {}

    /** KF-08: validasi stok & hitung total (tanpa membuat pesanan, tanpa lock). */
    public function ringkas(array $items): array
    {
        $grup = collect($items)->groupBy('produk_id')->map->sum('jumlah');
        $produk = Produk::whereIn('id', $grup->keys())->get()->keyBy('id');

        $baris = $grup->map(function ($jumlah, $id) use ($produk) {
            $p = $produk->get($id);
            $tersedia = ($p && $p->aktif) ? $p->stok_tersedia : 0;

            return [
                'produk_id' => $id,
                'nama_produk' => $p?->nama_produk,
                'harga' => $p?->harga,
                'jumlah' => $jumlah,
                'stok_tersedia' => $tersedia,
                'cukup' => $jumlah <= $tersedia,
                'subtotal' => $p ? round($p->harga * $jumlah, 2) : 0,
            ];
        })->values();

        return [
            'items' => $baris,
            'total' => round($baris->sum('subtotal'), 2),
            'valid' => $baris->every(fn ($b) => $b['cukup']),
            'ongkir_antar' => (float) config('apotek.ongkir', 5000),
        ];
    }

    /** KF-12, KF-31, KF-32, KF-35: buat pesanan + reservasi stok secara atomik. */
    public function buat(User $user, array $data): Pesanan
    {
        $pemenuhan = MetodePemenuhan::from($data['metode_pemenuhan']);
        $bayar = MetodePembayaran::from($data['metode_pembayaran']);

        if (!in_array($bayar->value, config("apotek.kombinasi.{$pemenuhan->value}"), true)) {
            throw ValidationException::withMessages(['metode_pembayaran' => 'Metode pembayaran tidak tersedia untuk metode pemenuhan ini.']);
        }

        $alamat = null;
        if ($pemenuhan === MetodePemenuhan::ANTAR) {
            $alamat = $data['alamat_pengiriman'] ?? $user->alamat;
            if (!$alamat) {
                throw ValidationException::withMessages(['alamat_pengiriman' => 'Alamat pengiriman wajib diisi untuk pesanan antar.']);
            }
        }

        return DB::transaction(function () use ($user, $data, $pemenuhan, $bayar, $alamat) {
            $items = collect($data['items'])->groupBy('produk_id')->map->sum('jumlah');
            $produk = $this->kunci($items->keys());

            $total = 0;
            $baris = [];
            foreach ($items as $id => $jumlah) {
                $p = $produk->get($id);
                if (!$p || !$p->aktif) {
                    throw ValidationException::withMessages(['items' => "Produk #{$id} tidak tersedia."]);
                }
                if ($p->stok_tersedia < $jumlah) {
                    throw ValidationException::withMessages(['items' => "Stok {$p->nama_produk} tidak mencukupi (tersedia {$p->stok_tersedia})."]);
                }
                $subtotal = round($p->harga * $jumlah, 2);
                $total += $subtotal;
                $baris[] = [$p, $jumlah, $subtotal];
            }
            // Ongkos kirim hanya untuk pesanan antar
            $ongkir = $pemenuhan === MetodePemenuhan::ANTAR
                ? (float) config('apotek.ongkir', 5000)
                : 0.0;
            $total += $ongkir;
            $nomor = 'APT' . now()->format('ymd') . '-' . strtoupper(Str::random(5));

            $pesanan = Pesanan::create([
                'user_id' => $user->id,
                'nomor_pesanan' => $nomor,
                'metode_pemenuhan' => $pemenuhan,
                'metode_pembayaran' => $bayar,
                'alamat_pengiriman' => $alamat,
                'ongkir' => $ongkir,
                'total' => $total,
                'status_pesanan' => StatusPesanan::MENUNGGU_KONFIRMASI,
                'reservasi_aktif' => true,
                'reservasi_kedaluwarsa_at' => now()->addMinutes(config("apotek.kedaluwarsa_menit.{$bayar->value}")),
            ]);

            foreach ($baris as [$p, $jumlah, $subtotal]) {
                DetailPesanan::create([
                    'pesanan_id' => $pesanan->id,
                    'produk_id' => $p->id,
                    'jumlah' => $jumlah,
                    'harga_satuan' => $p->harga, // harga dibekukan saat transaksi
                    'subtotal' => $subtotal,
                ]);
                $p->update(['stok_reservasi' => $p->stok_reservasi + $jumlah]);
            }

            Pembayaran::create([
                'pesanan_id' => $pesanan->id,
                'metode' => $bayar,
                'jumlah' => $total,
                'status_pembayaran' => StatusPembayaran::MENUNGGU,
                // Ganti dengan referensi dari penyedia QRIS saat integrasi
                'referensi_pembayaran' => $bayar === MetodePembayaran::QRIS ? 'QRIS-' . $nomor : null,
            ]);

            if ($pemenuhan === MetodePemenuhan::ANTAR) {
                Pengiriman::create([
                    'pesanan_id' => $pesanan->id,
                    'alamat_pengiriman' => $alamat,
                    'status_pengiriman' => StatusPengiriman::MENUNGGU_PENUGASAN,
                ]);
            }

            return $pesanan;
        });
    }

    /** KF-23: ubah status pesanan oleh admin (dengan validasi transisi). */
    public function ubahStatus(Pesanan $pesanan, StatusPesanan $tujuan, ?User $oleh = null, ?string $alasan = null): Pesanan
    {
        if ($tujuan === StatusPesanan::DIBATALKAN) {
            return $this->batalkan($pesanan, $oleh, $alasan ?: 'Dibatalkan oleh admin');
        }
        abort_if($tujuan === StatusPesanan::DALAM_PENGIRIMAN, 422, 'Mulai pengiriman melalui endpoint pengiriman.');

        return DB::transaction(function () use ($pesanan, $tujuan) {
            $p = Pesanan::lockForUpdate()->findOrFail($pesanan->id);
            $dari = $p->status_pesanan;

            abort_unless(
                in_array($tujuan, $dari->transisi($p->metode_pemenuhan), true),
                422,
                "Perubahan status {$dari->value} → {$tujuan->value} tidak diizinkan."
            );
            abort_if(
                $tujuan === StatusPesanan::DIPROSES && $p->metode_pembayaran === MetodePembayaran::QRIS && !$p->sudahDibayar(),
                422,
                'Pembayaran QRIS belum dikonfirmasi.'
            );

            if ($tujuan === StatusPesanan::SELESAI) {
                abort_unless($p->sudahDibayar(), 422, 'Pesanan belum dibayar. Catat pembayaran terlebih dahulu.');
                $p->pengiriman()
                    ->where('status_pengiriman', '!=', StatusPengiriman::TERKIRIM->value)
                    ->update(['status_pengiriman' => StatusPengiriman::TERKIRIM->value, 'waktu_sampai' => now()]);
                $this->selesai($p);
            } else {
                $p->update(['status_pesanan' => $tujuan]);
            }

            return $p->fresh();
        });
    }

    public function selesai(Pesanan $p): void
    {
        $p->update(['status_pesanan' => StatusPesanan::SELESAI, 'waktu_selesai' => now()]);
    }

    /** KF-38, KF-46: batalkan pesanan, lepas reservasi, kembalikan stok bila sudah terpotong. */
    public function batalkan(Pesanan $pesanan, ?User $oleh, string $alasan): Pesanan
    {
        return DB::transaction(function () use ($pesanan, $oleh, $alasan) {
            $p = Pesanan::lockForUpdate()->findOrFail($pesanan->id);

            abort_unless(
                in_array(StatusPesanan::DIBATALKAN, $p->status_pesanan->transisi($p->metode_pemenuhan), true),
                422,
                'Pesanan tidak dapat dibatalkan pada status ini.'
            );

            $this->lepasReservasi($p);

            if ($p->stok_dikurangi_at) {
                $detail = $p->detail()->orderBy('produk_id')->get();
                $produk = $this->kunci($detail->pluck('produk_id'));
                foreach ($detail as $d) {
                    $this->stok->ubah($produk[$d->produk_id], JenisMutasi::MASUK, $d->jumlah, $p, $oleh?->id, "Pembatalan {$p->nomor_pesanan}: {$alasan}");
                }
            }

            $p->pembayaran()
                ->where('status_pembayaran', StatusPembayaran::MENUNGGU->value)
                ->update(['status_pembayaran' => StatusPembayaran::DIBATALKAN->value]);
            $p->pengiriman()
                ->where('status_pengiriman', '!=', StatusPengiriman::TERKIRIM->value)
                ->update(['status_pengiriman' => StatusPengiriman::GAGAL->value]);

            $p->update([
                'status_pesanan' => StatusPesanan::DIBATALKAN,
                'waktu_selesai' => now(),
                'reservasi_aktif' => false,
            ]);

            return $p->fresh();
        });
    }

    /**
     * KF-34: kurangi stok fisik (sekali saja). Dipanggil dalam transaksi dengan $pesanan ter-lock.
     * Penanda stok_dikurangi_at menjamin konfirmasi berulang tidak memotong stok dua kali.
     */
    public function kurangiStok(Pesanan $pesanan, ?int $userId): void
    {
        if ($pesanan->stok_dikurangi_at) {
            return;
        }

        $detail = $pesanan->detail()->orderBy('produk_id')->get();
        $produk = $this->kunci($detail->pluck('produk_id'));

        foreach ($detail as $d) {
            $p = $produk[$d->produk_id];
            if ($pesanan->reservasi_aktif) {
                $p->stok_reservasi = max(0, $p->stok_reservasi - $d->jumlah);
            }
            $this->stok->ubah($p, JenisMutasi::KELUAR, -$d->jumlah, $pesanan, $userId, "Penjualan {$pesanan->nomor_pesanan}");
        }

        $pesanan->update(['stok_dikurangi_at' => now(), 'reservasi_aktif' => false]);
    }

    private function lepasReservasi(Pesanan $p): void
    {
        if (!$p->reservasi_aktif) {
            return;
        }
        $detail = $p->detail()->orderBy('produk_id')->get();
        $produk = $this->kunci($detail->pluck('produk_id'));
        foreach ($detail as $d) {
            $pr = $produk[$d->produk_id];
            $pr->update(['stok_reservasi' => max(0, $pr->stok_reservasi - $d->jumlah)]);
        }
    }

    /** Lock baris produk berurutan berdasarkan id agar tidak deadlock. */
    private function kunci(Collection $ids): Collection
    {
        return Produk::whereIn('id', $ids)->orderBy('id')->lockForUpdate()->get()->keyBy('id');
    }
}
