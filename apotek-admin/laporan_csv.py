"""Membuat paket ZIP berisi semua tabel laporan sebagai file CSV. Isi tabel diambil dari laporan_data."""
import zipfile
from datetime import datetime
from io import BytesIO

import laporan_data as ld

KETERANGAN = {
    "01_ringkasan": "Angka kunci periode ini dibanding periode sebelumnya",
    "02_per_hari": "Penjualan per hari: pesanan, unit, tunai, QRIS, total, rata-rata per pesanan",
    "03_per_metode_bayar": "Penjualan per metode pembayaran (tunai / QRIS)",
    "04_antar_vs_ambil": "Penjualan per cara pemenuhan (diantar / ambil di apotek atau kasir)",
    "05_status_pesanan": "Jumlah dan nilai pesanan yang dibuat pada periode, per status (termasuk dibatalkan)",
    "06_produk": "Semua produk yang terjual: unit, jumlah pesanan, omzet, porsi omzet",
    "07_kategori": "Omzet per kategori produk",
    "08_produk_tidak_terjual": "Produk aktif yang tidak terjual sama sekali pada periode",
    "09_per_jam": "Jumlah pesanan dan penjualan per jam (jam ramai)",
    "10_per_hari_dalam_minggu": "Jumlah pesanan dan penjualan per hari dalam seminggu",
    "11_pelanggan_teratas": "10 pelanggan terdaftar dengan belanja terbesar",
    "12_pelanggan_umum": "Penjualan kepada pembeli tanpa akun (Pelanggan Umum)",
    "13_kurir": "Kinerja kurir: tugas, terkirim, gagal, rata-rata waktu antar",
    "14_pergerakan_stok": "Barang masuk, terjual, dikembalikan, keluar manual, penyesuaian per produk",
    "15_transaksi": "Satu baris per transaksi berhasil, lengkap dengan daftar barang",
    "16_detail_item": "Satu baris per item barang pada setiap transaksi (data paling rinci)",
}


def buat_zip(d, dari, sampai, admin):
    """d = {'lap','lalu','produk','waktu','pelanggan','stok','transaksi','detail_item'} (hasil API)."""
    hari = (sampai - dari).days + 1
    lap = d["lap"]
    tabel = {
        "01_ringkasan": ld.tabel_ringkasan(lap, d["lalu"], hari),
        "02_per_hari": ld.tabel_per_hari(lap),
        "03_per_metode_bayar": ld.tabel_per_metode(lap),
        "04_antar_vs_ambil": ld.tabel_pemenuhan(lap),
        "05_status_pesanan": ld.tabel_status(lap),
        "06_produk": ld.tabel_produk(d["produk"]),
        "07_kategori": ld.tabel_kategori(d["produk"]),
        "08_produk_tidak_terjual": ld.tabel_tidak_laku(d["produk"]),
        "09_per_jam": ld.tabel_per_jam(d["waktu"]),
        "10_per_hari_dalam_minggu": ld.tabel_hari_minggu(d["waktu"]),
        "11_pelanggan_teratas": ld.tabel_pelanggan_teratas(d["pelanggan"]),
        "12_pelanggan_umum": ld.tabel_umum(d["pelanggan"]),
        "13_kurir": ld.tabel_kurir(d["pelanggan"]),
        "14_pergerakan_stok": ld.tabel_stok(d["stok"]),
        "15_transaksi": ld.tabel_transaksi(d["transaksi"]),
        "16_detail_item": ld.tabel_detail_item(d["detail_item"]),
    }

    baca = [
        "LAPORAN PENJUALAN",
        f"Periode : {dari:%d/%m/%Y} - {sampai:%d/%m/%Y} ({hari} hari)",
        f"Dicetak : {datetime.now():%d/%m/%Y %H:%M} oleh {admin}",
        "",
        "Catatan:",
        "- Penjualan dihitung dari pembayaran yang berhasil; pesanan dibatalkan tidak dihitung.",
        "- Angka uang berupa angka murni (tanpa 'Rp' dan titik) agar bisa dihitung di Excel.",
        "- Kolom bertanda (Rp) = rupiah, (%) = persen.",
        "- Semua waktu dalam WIB. File CSV berformat UTF-8 (terbaca benar di Excel).",
        "",
        "Isi paket:",
    ]
    baca += [f"  {nama}.csv  -  {KETERANGAN[nama]}" for nama in tabel]

    buf = BytesIO()
    with zipfile.ZipFile(buf, "w", zipfile.ZIP_DEFLATED) as z:
        z.writestr("00_baca_saya.txt", "\n".join(baca).encode("utf-8-sig"))
        for nama, df in tabel.items():
            z.writestr(f"{nama}.csv", df.to_csv(index=False).encode("utf-8-sig"))
    return buf.getvalue()