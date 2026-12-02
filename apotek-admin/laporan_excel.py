"""Membuat file Excel 'laporan akhir' (banyak sheet). Isi tabel diambil dari laporan_data."""
from datetime import datetime
from io import BytesIO

from openpyxl import Workbook
from openpyxl.styles import Alignment, Font, PatternFill
from openpyxl.utils import get_column_letter
from openpyxl.worksheet.properties import PageSetupProperties

import laporan_data as ld

NAMA_APOTEK = "APOTEK"  # ganti dengan nama apotekmu
HIJAU = "0F9D8A"
FMT_UANG = "#,##0"
FMT_TGL = "dd/mm/yyyy"
FMT_PERSEN = '0.0"%"'


def _nilai(x):
    """Nilai pandas/numpy -> nilai Python biasa yang bisa ditulis openpyxl."""
    import pandas as pd

    if x is None:
        return None
    try:
        if pd.isna(x):
            return None
    except (TypeError, ValueError):
        pass
    return x.item() if hasattr(x, "item") else x


def _format_kolom(nama):
    """Format sel menurut nama kolom."""
    if "(Rp)" in nama:
        return FMT_UANG
    if "(%)" in nama:
        return FMT_PERSEN
    if "(menit)" in nama:
        return "0.0"
    if nama == "Tanggal":
        return FMT_TGL
    return None


def _header(sel):
    sel.font = Font(bold=True, color="FFFFFF")
    sel.fill = PatternFill("solid", fgColor=HIJAU)
    sel.alignment = Alignment(horizontal="center", vertical="center", wrap_text=True)


def _judul(ws, r, teks):
    ws.cell(row=r, column=1, value=teks).font = Font(bold=True, size=12, color=HIJAU)


def _blok(ws, r, judul, df, jumlah=()):
    """Judul di baris r, tabel di bawahnya. Mengembalikan baris untuk judul blok berikutnya."""
    _judul(ws, r, judul)
    h = r + 1
    if df.empty:
        ws.cell(row=h, column=1, value="(tidak ada data)").font = Font(italic=True, color="888888")
        return r + 3

    for j, nama in enumerate(df.columns, start=1):
        _header(ws.cell(row=h, column=j, value=nama))
    for i, baris in enumerate(df.itertuples(index=False), start=h + 1):
        for j, (nama, nilai) in enumerate(zip(df.columns, baris), start=1):
            sel = ws.cell(row=i, column=j, value=_nilai(nilai))
            fmt = _format_kolom(nama)
            if fmt:
                sel.number_format = fmt

    akhir = h + len(df)
    if jumlah:
        akhir += 1
        ws.cell(row=akhir, column=1, value="TOTAL").font = Font(bold=True)
        for j, nama in enumerate(df.columns, start=1):
            if nama in jumlah:
                sel = ws.cell(row=akhir, column=j, value=_nilai(df[nama].sum()))
                sel.font = Font(bold=True)
                fmt = _format_kolom(nama)
                if fmt:
                    sel.number_format = fmt
    return akhir + 2


def _kepala(ws, judul, dari, sampai):
    ws["A1"] = f"{judul} · {NAMA_APOTEK}"
    ws["A1"].font = Font(bold=True, size=14, color=HIJAU)
    ws["A2"] = f"Periode: {dari:%d/%m/%Y} – {sampai:%d/%m/%Y}"
    ws["A2"].font = Font(color="555555")


def _rapikan(ws):
    for kolom in ws.columns:
        lebar = max((len(str(s.value)) for s in kolom if s.value is not None), default=8)
        ws.column_dimensions[get_column_letter(kolom[0].column)].width = min(max(lebar + 2, 10), 45)
    ws.page_setup.orientation = "landscape"
    ws.sheet_properties.pageSetUpPr = PageSetupProperties(fitToPage=True)
    ws.page_setup.fitToHeight = 0  # lebar muat 1 halaman, tinggi bebas


def _sheet(wb, nama, judul, dari, sampai, bekukan=False):
    ws = wb.create_sheet(nama)
    _kepala(ws, judul, dari, sampai)
    if bekukan:
        ws.freeze_panes = "A6"  # judul + header tabel tetap terlihat saat menggulir
    return ws


def _ringkasan(ws, r, baris):
    _judul(ws, r, "Ringkasan")
    for j, nama in enumerate(["Keterangan", "Periode ini", "Periode sebelumnya", "Perubahan"], start=1):
        _header(ws.cell(row=r + 1, column=j, value=nama))
    for i, (label, nilai, lalu, jenis) in enumerate(baris, start=r + 2):
        ws.cell(row=i, column=1, value=label)
        for kol, v in ((2, nilai), (3, lalu)):
            sel = ws.cell(row=i, column=kol, value=v)
            sel.number_format = {"uang": FMT_UANG, "persen": FMT_PERSEN, "desimal": "0.0"}.get(jenis, "0")
        if lalu and jenis != "persen":
            sel = ws.cell(row=i, column=4, value=(nilai - lalu) / lalu * 100)
            sel.number_format = '+0.0"%";-0.0"%";0.0"%"'
    return r + len(baris) + 4


def buat_excel(d, dari, sampai, admin):
    """d = {'lap','lalu','produk','waktu','pelanggan','stok','transaksi','detail_item'} (hasil API)."""
    wb = Workbook()
    hari = (sampai - dari).days + 1
    lap = d["lap"]

    # --- Ringkasan
    ws = wb.active
    ws.title = "Ringkasan"
    ws["A1"] = f"LAPORAN PENJUALAN {NAMA_APOTEK}"
    ws["A1"].font = Font(bold=True, size=16, color=HIJAU)
    ws["A2"] = f"Periode: {dari:%d/%m/%Y} – {sampai:%d/%m/%Y} ({hari} hari)"
    ws["A3"] = f"Dicetak: {datetime.now():%d/%m/%Y %H:%M} oleh {admin}"
    ws["A4"] = "Penjualan dihitung dari pembayaran berhasil; pesanan dibatalkan tidak dihitung."
    ws["A5"] = "Perbandingan terhadap periode sebelumnya yang sama panjangnya."
    for sel in ("A2", "A3", "A4", "A5"):
        ws[sel].font = Font(color="555555")
    r = _ringkasan(ws, 7, ld.baris_ringkasan(lap, d["lalu"], hari))
    r = _blok(ws, r, "Per metode pembayaran", ld.tabel_per_metode(lap), jumlah=("Jumlah transaksi", "Total (Rp)"))
    r = _blok(ws, r, "Antar vs ambil", ld.tabel_pemenuhan(lap), jumlah=("Jumlah pesanan", "Total (Rp)"))
    _blok(ws, r, "Status pesanan yang dibuat pada periode ini", ld.tabel_status(lap), jumlah=("Jumlah pesanan", "Nilai (Rp)"))
    _rapikan(ws)

    # --- Per Hari
    ws = _sheet(wb, "Per Hari", "Penjualan per hari", dari, sampai, bekukan=True)
    _blok(ws, 4, "Rincian harian", ld.tabel_per_hari(lap),
          jumlah=("Jumlah pesanan", "Unit terjual", "Tunai (Rp)", "QRIS (Rp)", "Total (Rp)"))
    _rapikan(ws)

    # --- Produk
    ws = _sheet(wb, "Produk", "Penjualan per produk", dari, sampai)
    r = _blok(ws, 4, "Semua produk terjual (urut omzet)", ld.tabel_produk(d["produk"]),
              jumlah=("Terjual (unit)", "Omzet (Rp)"))
    r = _blok(ws, r, "Omzet per kategori", ld.tabel_kategori(d["produk"]), jumlah=("Terjual (unit)", "Omzet (Rp)"))
    _blok(ws, r, "Produk aktif yang tidak terjual pada periode ini", ld.tabel_tidak_laku(d["produk"]))
    _rapikan(ws)

    # --- Waktu
    ws = _sheet(wb, "Waktu", "Waktu ramai", dari, sampai)
    r = _blok(ws, 4, "Per jam", ld.tabel_per_jam(d["waktu"]), jumlah=("Jumlah pesanan", "Total (Rp)"))
    _blok(ws, r, "Per hari dalam seminggu", ld.tabel_hari_minggu(d["waktu"]), jumlah=("Jumlah pesanan", "Total (Rp)"))
    _rapikan(ws)

    # --- Pelanggan & Kurir
    ws = _sheet(wb, "Pelanggan & Kurir", "Pelanggan dan kurir", dari, sampai)
    r = _blok(ws, 4, "Pembeli tanpa akun (Pelanggan Umum)", ld.tabel_umum(d["pelanggan"]))
    r = _blok(ws, r, "10 pelanggan terdaftar teratas", ld.tabel_pelanggan_teratas(d["pelanggan"]))
    _blok(ws, r, "Kinerja kurir (pesanan antar yang dibuat pada periode ini)", ld.tabel_kurir(d["pelanggan"]))
    _rapikan(ws)

    # --- Stok
    ws = _sheet(wb, "Stok", "Pergerakan stok", dari, sampai, bekukan=True)
    _blok(ws, 4, "Pergerakan stok per produk (hanya produk yang bergerak pada periode ini)", ld.tabel_stok(d["stok"]),
          jumlah=("Masuk", "Terjual", "Dikembalikan (batal)", "Keluar manual", "Penyesuaian"))
    _rapikan(ws)

    # --- Transaksi
    ws = _sheet(wb, "Transaksi", "Daftar transaksi", dari, sampai, bekukan=True)
    if d["transaksi"].get("dibatasi"):
        ws["A3"] = "Hanya 5.000 transaksi pertama yang ditampilkan. Persempit periodenya."
        ws["A3"].font = Font(bold=True, color="C0392B")
    _blok(ws, 4, "Semua transaksi berhasil", ld.tabel_transaksi(d["transaksi"]), jumlah=("Item", "Total (Rp)"))
    _rapikan(ws)

    # --- Detail Item
    ws = _sheet(wb, "Detail Item", "Detail per item barang", dari, sampai, bekukan=True)
    if d["detail_item"].get("dibatasi"):
        ws["A3"] = "Hanya 20.000 baris pertama yang ditampilkan. Persempit periodenya."
        ws["A3"].font = Font(bold=True, color="C0392B")
    _blok(ws, 4, "Satu baris untuk setiap produk pada setiap transaksi", ld.tabel_detail_item(d["detail_item"]),
          jumlah=("Jumlah", "Subtotal (Rp)"))
    _rapikan(ws)

    buf = BytesIO()
    wb.save(buf)
    return buf.getvalue()