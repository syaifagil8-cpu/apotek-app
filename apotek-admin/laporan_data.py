"""Satu tempat yang menentukan isi setiap tabel laporan.
Layar, file Excel, dan ZIP CSV semuanya memakai fungsi di sini, jadi isinya selalu sama.

Aturan nama kolom (dipakai untuk memformat otomatis):
  '(Rp)' = uang, '(%)' = persen, '(menit)' = desimal, 'Tanggal' = tanggal.
Nilai di sini selalu ANGKA ASLI (bukan teks 'Rp 12.500'), supaya bisa dihitung di Excel.
"""
import pandas as pd

HARI = ["Senin", "Selasa", "Rabu", "Kamis", "Jumat", "Sabtu", "Minggu"]
LABEL_PEMENUHAN = {"ANTAR": "Diantar", "AMBIL": "Ambil di apotek / kasir"}
LABEL_STATUS = {
    "MENUNGGU_KONFIRMASI": "Menunggu konfirmasi", "DIPROSES": "Diproses", "SIAP_DIAMBIL": "Siap diambil",
    "DALAM_PENGIRIMAN": "Dalam pengiriman", "SELESAI": "Selesai", "DIBATALKAN": "Dibatalkan",
}
URUTAN_STATUS = list(LABEL_STATUS)


# ---------- alat bantu ----------
def _df(rows, kolom):
    """DataFrame dengan kolom pasti ada, walaupun datanya kosong atau kuncinya belum dikirim API."""
    return pd.DataFrame(rows, columns=kolom)


def _porsi(seri):
    total = seri.sum()
    return seri / total * 100 if total else seri * 0


def _bagi(a, b):
    return a / b if b else 0


def _waktu(seri):
    """Teks waktu UTC dari API -> 'dd/mm/yyyy jj:mm' zona WIB."""
    return pd.to_datetime(seri, utc=True).dt.tz_convert("Asia/Jakarta").dt.strftime("%d/%m/%Y %H:%M")


def angka(lap):
    status = {s["status_pesanan"]: s for s in lap["per_status"]}
    batal = status.get("DIBATALKAN", {"jumlah": 0, "nilai": 0})
    return {
        "total": float(lap["total_penjualan"]), "n": int(lap["jumlah_pesanan"]), "unit": int(lap["unit_terjual"]),
        "dibuat": sum(int(s["jumlah"]) for s in lap["per_status"]),
        "batal": int(batal["jumlah"]), "nilai_batal": float(batal["nilai"] or 0),
    }


# ---------- Ringkasan ----------
def baris_ringkasan(lap, lalu, hari):
    """[(keterangan, periode ini, periode sebelumnya, jenis)] ; jenis = uang/angka/desimal/persen."""
    a, b = angka(lap), angka(lalu)
    return [
        ("Total penjualan (Rp)", a["total"], b["total"], "uang"),
        ("Jumlah pesanan terbayar", a["n"], b["n"], "angka"),
        ("Unit terjual", a["unit"], b["unit"], "angka"),
        ("Rata-rata per pesanan (Rp)", _bagi(a["total"], a["n"]), _bagi(b["total"], b["n"]), "uang"),
        ("Rata-rata per hari (Rp)", a["total"] / hari, b["total"] / hari, "uang"),
        ("Item per pesanan", _bagi(a["unit"], a["n"]), _bagi(b["unit"], b["n"]), "desimal"),
        ("Pesanan dibuat (semua status)", a["dibuat"], b["dibuat"], "angka"),
        ("Pesanan dibatalkan", a["batal"], b["batal"], "angka"),
        ("Tingkat pembatalan (%)", _bagi(a["batal"], a["dibuat"]) * 100, _bagi(b["batal"], b["dibuat"]) * 100, "persen"),
        ("Nilai pesanan dibatalkan (Rp)", a["nilai_batal"], b["nilai_batal"], "uang"),
    ]


def tabel_ringkasan(lap, lalu, hari):
    return pd.DataFrame([
        {"Keterangan": k, "Periode ini": n, "Periode sebelumnya": b,
         "Perubahan (%)": ((n - b) / b * 100) if (b and j != "persen") else None}
        for k, n, b, j in baris_ringkasan(lap, lalu, hari)
    ])


def tabel_per_metode(lap):
    pm = _df(lap["per_metode"], ["metode", "jumlah_transaksi", "total"])
    pm["total"] = pm["total"].astype(float)
    return pd.DataFrame({
        "Metode": pm["metode"], "Jumlah transaksi": pm["jumlah_transaksi"].astype(int),
        "Total (Rp)": pm["total"], "Porsi (%)": _porsi(pm["total"]),
    })


def tabel_pemenuhan(lap):
    pp = _df(lap["per_pemenuhan"], ["metode_pemenuhan", "jumlah_pesanan", "total"])
    pp["total"] = pp["total"].astype(float)
    return pd.DataFrame({
        "Pemenuhan": pp["metode_pemenuhan"].map(LABEL_PEMENUHAN), "Jumlah pesanan": pp["jumlah_pesanan"].astype(int),
        "Total (Rp)": pp["total"], "Porsi (%)": _porsi(pp["total"]),
    })


def tabel_status(lap):
    s = _df(lap["per_status"], ["status_pesanan", "jumlah", "nilai"])
    s["urut"] = s["status_pesanan"].map(lambda x: URUTAN_STATUS.index(x) if x in URUTAN_STATUS else 99)
    s = s.sort_values("urut")
    return pd.DataFrame({
        "Status": s["status_pesanan"].map(LABEL_STATUS), "Jumlah pesanan": s["jumlah"].astype(int),
        "Nilai (Rp)": s["nilai"].astype(float),
    })


def tabel_per_hari(lap):
    df = _df(lap["per_hari"], ["tanggal", "total", "jumlah_pesanan", "unit_terjual", "tunai", "qris"])
    tgl = pd.to_datetime(df["tanggal"])
    total = df["total"].astype(float)
    n = df["jumlah_pesanan"].astype(int)
    return pd.DataFrame({
        "Tanggal": tgl.dt.date,
        "Hari": tgl.dt.weekday.map(lambda i: HARI[i]),
        "Jumlah pesanan": n,
        "Unit terjual": df["unit_terjual"].fillna(0).astype(int),
        "Tunai (Rp)": df["tunai"].fillna(0).astype(float),
        "QRIS (Rp)": df["qris"].fillna(0).astype(float),
        "Total (Rp)": total,
        "Rata-rata per pesanan (Rp)": (total / n.where(n != 0)).fillna(0),
    })


# ---------- Produk ----------
def tabel_produk(p):
    df = _df(p["produk"], ["kode_produk", "nama_produk", "nama_kategori", "terjual", "jumlah_pesanan", "omzet"])
    df["omzet"] = df["omzet"].astype(float)
    return pd.DataFrame({
        "Kode": df["kode_produk"], "Produk": df["nama_produk"], "Kategori": df["nama_kategori"],
        "Terjual (unit)": df["terjual"].astype(int), "Jumlah pesanan": df["jumlah_pesanan"].astype(int),
        "Omzet (Rp)": df["omzet"], "Porsi omzet (%)": _porsi(df["omzet"]),
    })


def tabel_kategori(p):
    k = _df(p["per_kategori"], ["nama_kategori", "terjual", "omzet"])
    k["omzet"] = k["omzet"].astype(float)
    return pd.DataFrame({
        "Kategori": k["nama_kategori"], "Terjual (unit)": k["terjual"].astype(int),
        "Omzet (Rp)": k["omzet"], "Porsi omzet (%)": _porsi(k["omzet"]),
    })


def tabel_tidak_laku(p):
    t = _df(p["tidak_laku"], ["kode_produk", "nama_produk", "stok"])
    return pd.DataFrame({"Kode": t["kode_produk"], "Produk": t["nama_produk"], "Stok": t["stok"]})


# ---------- Waktu ----------
def tabel_per_jam(w):
    j = _df(w["per_jam"], ["jam", "jumlah_pesanan", "total"])
    return pd.DataFrame({
        "Jam": [f"{int(x):02d}:00–{int(x) + 1:02d}:00" for x in j["jam"]],
        "Jumlah pesanan": j["jumlah_pesanan"].astype(int), "Total (Rp)": j["total"].astype(float),
    })


def tabel_hari_minggu(w):
    h = _df(w["per_hari_minggu"], ["hari", "jumlah_pesanan", "total"])
    return pd.DataFrame({
        "Hari": h["hari"], "Jumlah pesanan": h["jumlah_pesanan"].astype(int), "Total (Rp)": h["total"].astype(float),
    })


# ---------- Pelanggan & kurir ----------
def tabel_umum(p):
    u = p.get("pelanggan_umum") or {}
    return pd.DataFrame([{"Jumlah pesanan": int(u.get("jumlah_pesanan") or 0), "Total (Rp)": float(u.get("total") or 0)}])


def tabel_pelanggan_teratas(p):
    t = _df(p["pelanggan_teratas"], ["nama", "jumlah_pesanan", "total"])
    return pd.DataFrame({
        "Pelanggan": t["nama"], "Jumlah pesanan": t["jumlah_pesanan"].astype(int),
        "Total belanja (Rp)": t["total"].astype(float),
    })


def tabel_kurir(p):
    k = _df(p["kurir"], ["nama", "jumlah_tugas", "terkirim", "gagal", "rata_menit"])
    tugas = k["jumlah_tugas"].astype(int)
    terkirim = k["terkirim"].astype(int)
    return pd.DataFrame({
        "Kurir": k["nama"], "Tugas": tugas, "Terkirim": terkirim, "Gagal": k["gagal"].astype(int),
        "Berhasil (%)": terkirim / tugas.where(tugas != 0) * 100,
        "Rata-rata waktu antar (menit)": pd.to_numeric(k["rata_menit"], errors="coerce").round(1),
    })


# ---------- Stok ----------
def tabel_stok(s):
    kolom = ["kode_produk", "nama_produk", "satuan", "barang_masuk", "terjual", "dikembalikan", "keluar_manual", "penyesuaian", "stok"]
    df = _df(s["produk"], kolom)
    for k in kolom[3:]:
        df[k] = df[k].astype(int)
    return pd.DataFrame({
        "Kode": df["kode_produk"], "Produk": df["nama_produk"], "Satuan": df["satuan"],
        "Masuk": df["barang_masuk"], "Terjual": df["terjual"], "Dikembalikan (batal)": df["dikembalikan"],
        "Keluar manual": df["keluar_manual"], "Penyesuaian": df["penyesuaian"], "Stok sekarang": df["stok"],
    })


# ---------- Transaksi ----------
KOLOM_TRANSAKSI = ["Waktu bayar", "No. Pesanan", "Pelanggan", "Pemenuhan", "Bayar", "Barang", "Item", "Total (Rp)"]
KOLOM_ITEM = ["Waktu bayar", "No. Pesanan", "Pelanggan", "Pemenuhan", "Bayar", "Kode", "Produk", "Kategori",
              "Jumlah", "Harga satuan (Rp)", "Subtotal (Rp)"]


def tabel_transaksi(t):
    kolom = ["waktu_bayar", "nomor_pesanan", "pelanggan", "metode_pemenuhan", "metode_pembayaran", "barang", "jumlah_item", "total"]
    df = _df(t["transaksi"], kolom)
    if df.empty:
        return pd.DataFrame(columns=KOLOM_TRANSAKSI)
    return pd.DataFrame({
        "Waktu bayar": _waktu(df["waktu_bayar"]), "No. Pesanan": df["nomor_pesanan"], "Pelanggan": df["pelanggan"],
        "Pemenuhan": df["metode_pemenuhan"].map(LABEL_PEMENUHAN), "Bayar": df["metode_pembayaran"],
        "Barang": df["barang"], "Item": df["jumlah_item"].astype(int), "Total (Rp)": df["total"].astype(float),
    })


def tabel_detail_item(t):
    kolom = ["waktu_bayar", "nomor_pesanan", "pelanggan", "metode_pemenuhan", "metode_pembayaran",
             "kode_produk", "nama_produk", "nama_kategori", "jumlah", "harga_satuan", "subtotal"]
    df = _df(t["item"], kolom)
    if df.empty:
        return pd.DataFrame(columns=KOLOM_ITEM)
    return pd.DataFrame({
        "Waktu bayar": _waktu(df["waktu_bayar"]), "No. Pesanan": df["nomor_pesanan"], "Pelanggan": df["pelanggan"],
        "Pemenuhan": df["metode_pemenuhan"].map(LABEL_PEMENUHAN), "Bayar": df["metode_pembayaran"],
        "Kode": df["kode_produk"], "Produk": df["nama_produk"], "Kategori": df["nama_kategori"],
        "Jumlah": df["jumlah"].astype(int), "Harga satuan (Rp)": df["harga_satuan"].astype(float),
        "Subtotal (Rp)": df["subtotal"].astype(float),
    })