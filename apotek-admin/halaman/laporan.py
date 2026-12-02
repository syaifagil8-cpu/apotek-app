from datetime import date, timedelta

import pandas as pd
import streamlit as st

import api
import laporan_data as ld
from laporan_csv import buat_zip
from laporan_excel import buat_excel
from util import rupiah, tampilkan_error

st.title("📈 Laporan")

hari_ini = date.today()
PRESET = ["Hari ini", "7 hari terakhir", "30 hari terakhir", "Bulan ini", "Bulan lalu", "Kustom"]
BAGIAN_NAMA = ["📊 Ringkasan", "💊 Produk", "🕒 Waktu", "👥 Pelanggan & Kurir", "📦 Stok", "🧾 Transaksi"]
MIME_XLSX = "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
JALUR_DATA = ["produk", "waktu", "pelanggan", "stok", "transaksi", "detail-item"]


def rentang_preset(nama):
    if nama == "Hari ini":
        return hari_ini, hari_ini
    if nama == "7 hari terakhir":
        return hari_ini - timedelta(days=6), hari_ini
    if nama == "30 hari terakhir":
        return hari_ini - timedelta(days=29), hari_ini
    if nama == "Bulan ini":
        return hari_ini.replace(day=1), hari_ini
    akhir = hari_ini.replace(day=1) - timedelta(days=1)  # Bulan lalu
    return akhir.replace(day=1), akhir


@st.cache_data(ttl=30, show_spinner=False)
def ambil(token, jalur, dari, sampai):
    # token ikut jadi kunci cache supaya hasil tiap sesi login terpisah
    return api.get(
        f"/admin/laporan/{jalur}",
        params={"dari": dari.isoformat(), "sampai": sampai.isoformat()},
    )


def persen(sekarang, lalu):
    if not lalu:
        return None
    return f"{(sekarang - lalu) / lalu * 100:+.0f}%"


# ---------- Penampil tabel: layar memakai teks 'Rp 12.500', file memakai angka asli ----------
def tampil(df):
    d = df.copy()
    for kolom in d.columns:
        if "(Rp)" in kolom:
            d[kolom] = d[kolom].map(rupiah)
    return d


def konfigurasi(df):
    return {
        k: st.column_config.ProgressColumn(k, min_value=0, max_value=100, format="%.0f")
        for k in df.columns
        if "(%)" in k
    }


def tabel(df):
    st.dataframe(tampil(df), hide_index=True, use_container_width=True, column_config=konfigurasi(df))


def unduh(df, nama):
    st.download_button(
        f"⬇️ {nama}.csv",
        df.to_csv(index=False).encode("utf-8-sig"),  # utf-8-sig supaya terbaca benar di Excel
        file_name=f"{nama}_{dari}_{sampai}.csv",
        mime="text/csv",
        key=f"unduh_{nama}",
    )


def unduh_bagian(daftar):
    with st.expander("⬇️ Unduh CSV bagian ini"):
        for nama, df in daftar.items():
            unduh(df, nama)


def kartu_baris(daftar):
    for kolom, (label, nilai, delta) in zip(st.columns(len(daftar)), daftar):
        with kolom:
            with st.container(border=True):
                st.metric(label, nilai, delta=delta)


# ================= Pilih periode =================
f1, f2 = st.columns([3, 1])
pilih = f1.selectbox("Periode", PRESET)
if f2.button("🔄 Segarkan", use_container_width=True):
    ambil.clear()

if pilih == "Kustom":
    nilai = st.date_input(
        "Pilih rentang tanggal",
        value=(hari_ini - timedelta(days=6), hari_ini),
        max_value=hari_ini,
    )
    if len(nilai) != 2:
        st.info("Pilih tanggal awal dan tanggal akhir.")
        st.stop()
    dari, sampai = nilai
else:
    dari, sampai = rentang_preset(pilih)

panjang = (sampai - dari).days + 1
dari_lalu = dari - timedelta(days=panjang)
sampai_lalu = dari - timedelta(days=1)
tok = st.session_state["token"]

st.caption(
    f"Periode **{dari:%d/%m/%Y} – {sampai:%d/%m/%Y}** ({panjang} hari). "
    "Penjualan dihitung dari pembayaran yang berhasil; pesanan dibatalkan tidak ikut dihitung."
)


# ================= Laporan akhir lengkap (Excel + ZIP CSV) =================
def kumpulkan():
    data = {j.replace("-", "_"): ambil(tok, j, dari, sampai) for j in JALUR_DATA}
    data["lap"] = ambil(tok, "rentang", dari, sampai)
    data["lalu"] = ambil(tok, "rentang", dari_lalu, sampai_lalu)
    return data


with st.container(border=True):
    kiri, kanan = st.columns([3, 2])
    kiri.markdown(
        "**📥 Laporan akhir lengkap**  \n"
        "Satu paket berisi semua bagian laporan: ringkasan, per hari (tunai/QRIS/unit), produk, kategori, "
        "waktu ramai, pelanggan, kurir, pergerakan stok, seluruh transaksi, dan **detail per item barang**. "
        "Pilih **Excel** (satu file, banyak sheet) atau **ZIP CSV** (satu CSV per bagian)."
    )
    if kanan.button("Siapkan laporan lengkap", use_container_width=True):
        try:
            with st.spinner("Mengumpulkan data laporan..."):
                data = kumpulkan()
                admin = st.session_state["user"]["nama"]
                st.session_state["paket"] = {
                    "kunci": (dari, sampai),
                    "xlsx": buat_excel(data, dari, sampai, admin),
                    "zip": buat_zip(data, dari, sampai, admin),
                }
        except api.ApiError as e:
            tampilkan_error(e)

    paket = st.session_state.get("paket")
    if paket and paket["kunci"] == (dari, sampai):
        b1, b2 = kanan.columns(2)
        b1.download_button(
            "⬇️ Excel (.xlsx)", paket["xlsx"], file_name=f"Laporan_Penjualan_{dari}_{sampai}.xlsx",
            mime=MIME_XLSX, type="primary", use_container_width=True,
        )
        b2.download_button(
            "⬇️ CSV (.zip)", paket["zip"], file_name=f"Laporan_CSV_{dari}_{sampai}.zip",
            mime="application/zip", use_container_width=True,
        )


# ================= Bagian 1: Ringkasan =================
def bagian_ringkasan():
    lap = ambil(tok, "rentang", dari, sampai)
    lalu = ambil(tok, "rentang", dari_lalu, sampai_lalu)
    a, b = ld.angka(lap), ld.angka(lalu)

    kartu_baris([
        ("💰 Total penjualan", rupiah(a["total"]), persen(a["total"], b["total"])),
        ("🧾 Pesanan terbayar", a["n"], persen(a["n"], b["n"])),
        ("📦 Unit terjual", a["unit"], persen(a["unit"], b["unit"])),
        ("🧮 Rata-rata per pesanan", rupiah(a["total"] / a["n"] if a["n"] else 0), None),
    ])
    kartu_baris([
        ("📅 Rata-rata per hari", rupiah(a["total"] / panjang), None),
        ("🛍️ Item per pesanan", f"{a['unit'] / a['n']:.1f}" if a["n"] else "0", None),
        ("❌ Pesanan dibatalkan", f"{a['batal']} dari {a['dibuat']}", f"{a['batal'] / a['dibuat'] * 100:.0f}%" if a["dibuat"] else None),
        ("💸 Nilai yang batal", rupiah(a["nilai_batal"]), None),
    ])
    st.caption("Persentase hijau/merah dibandingkan periode sebelumnya yang sama panjang. Tidak muncul kalau periode sebelumnya kosong.")

    if a["n"] == 0:
        st.info("Belum ada penjualan pada periode ini.")
        return

    harian = ld.tabel_per_hari(lap)
    with st.container(border=True):
        st.markdown("**Penjualan per hari (tunai vs QRIS)**")
        if len(harian) > 1:
            grafik = harian.copy()
            grafik.index = pd.to_datetime(grafik["Tanggal"])
            st.bar_chart(grafik[["Tunai (Rp)", "QRIS (Rp)"]], color=["#0F9D8A", "#F59E0B"], height=280)
        else:
            st.caption("Grafik tersedia untuk periode lebih dari satu hari.")

    metode, pemenuhan, status = ld.tabel_per_metode(lap), ld.tabel_pemenuhan(lap), ld.tabel_status(lap)
    k1, k2 = st.columns(2)
    with k1:
        with st.container(border=True):
            st.markdown("**Per metode pembayaran**")
            tabel(metode)
    with k2:
        with st.container(border=True):
            st.markdown("**Antar vs ambil**")
            tabel(pemenuhan)
    with st.container(border=True):
        st.markdown("**Status pesanan yang dibuat pada periode ini**")
        tabel(status)
    with st.expander("📋 Rincian per hari"):
        tabel(harian)

    unduh_bagian({
        "ringkasan": ld.tabel_ringkasan(lap, lalu, panjang), "per_hari": harian,
        "per_metode_bayar": metode, "antar_vs_ambil": pemenuhan, "status_pesanan": status,
    })


# ================= Bagian 2: Produk =================
def bagian_produk():
    d = ambil(tok, "produk", dari, sampai)
    produk, kategori, tidak_laku = ld.tabel_produk(d), ld.tabel_kategori(d), ld.tabel_tidak_laku(d)

    if produk.empty:
        st.info("Belum ada produk terjual pada periode ini.")
    else:
        urut = st.radio("Peringkat berdasarkan", ["Omzet", "Jumlah terjual"], horizontal=True)
        kolom = "Omzet (Rp)" if urut == "Omzet" else "Terjual (unit)"
        terurut = produk.sort_values(kolom, ascending=False)
        atas = terurut.iloc[0]
        st.info(f"🏆 Terlaris menurut {urut.lower()}: **{atas['Produk']}** ({atas['Terjual (unit)']} unit · {rupiah(atas['Omzet (Rp)'])}).")

        kiri, kanan = st.columns(2)
        with kiri:
            with st.container(border=True):
                st.markdown(f"**10 produk teratas ({urut.lower()})**")
                tabel(terurut.head(10)[["Produk", "Terjual (unit)", "Omzet (Rp)", "Porsi omzet (%)"]])
        with kanan:
            with st.container(border=True):
                st.markdown("**Omzet per kategori**")
                st.bar_chart(kategori.set_index("Kategori")["Omzet (Rp)"], color="#0F9D8A", height=220)
                tabel(kategori)

        with st.container(border=True):
            st.markdown("**Semua produk terjual**")
            cari = st.text_input("Cari produk", key="cari_lap_produk")
            semua = produk
            if cari:
                semua = produk[produk["Produk"].str.contains(cari, case=False, na=False, regex=False)]
            tabel(semua)

    with st.expander(f"🐢 Produk aktif yang tidak terjual pada periode ini ({len(tidak_laku)})"):
        if tidak_laku.empty:
            st.success("Semua produk aktif terjual setidaknya sekali.")
        else:
            tabel(tidak_laku)

    unduh_bagian({"produk": produk, "kategori": kategori, "produk_tidak_terjual": tidak_laku})


# ================= Bagian 3: Waktu =================
def bagian_waktu():
    d = ambil(tok, "waktu", dari, sampai)
    jam = pd.DataFrame(d["per_jam"])
    hari = pd.DataFrame(d["per_hari_minggu"])
    if jam["jumlah_pesanan"].sum() == 0:
        st.info("Belum ada penjualan pada periode ini.")
        return

    puncak = jam.loc[jam["jumlah_pesanan"].idxmax()]
    hari_top = hari.loc[hari["jumlah_pesanan"].idxmax()]
    j = int(puncak["jam"])
    st.info(
        f"🕒 Jam tersibuk: **{j:02d}:00–{j + 1:02d}:00** ({int(puncak['jumlah_pesanan'])} pesanan). "
        f"📅 Hari tersibuk: **{hari_top['hari']}** ({int(hari_top['jumlah_pesanan'])} pesanan)."
    )

    kiri, kanan = st.columns(2)
    with kiri:
        with st.container(border=True):
            st.markdown("**Jumlah pesanan per jam**")
            grafik = jam.copy()
            grafik.index = [f"{int(x):02d}" for x in grafik["jam"]]  # nol di depan, supaya urut benar
            st.bar_chart(grafik["jumlah_pesanan"], color="#0F9D8A", height=280)
    with kanan:
        with st.container(border=True):
            st.markdown("**Jumlah pesanan per hari dalam seminggu**")
            grafik = hari.copy()
            grafik.index = [f"{i + 1}. {n}" for i, n in enumerate(grafik["hari"])]  # awalan angka, supaya urut Senin–Minggu
            st.bar_chart(grafik["jumlah_pesanan"], color="#0F9D8A", height=280)

    st.caption("Waktu dihitung dari saat pembayaran berhasil. Makin banyak data, makin bisa dipercaya polanya.")
    unduh_bagian({"per_jam": ld.tabel_per_jam(d), "per_hari_dalam_minggu": ld.tabel_hari_minggu(d)})


# ================= Bagian 4: Pelanggan & Kurir =================
def bagian_pelanggan():
    d = ambil(tok, "pelanggan", dari, sampai)
    umum, teratas, kurir = ld.tabel_umum(d), ld.tabel_pelanggan_teratas(d), ld.tabel_kurir(d)

    kartu_baris([
        ("🏪 Pembeli tanpa akun (Pelanggan Umum)", f"{int(umum.iloc[0]['Jumlah pesanan'])} pesanan", None),
        ("💵 Nilainya", rupiah(umum.iloc[0]["Total (Rp)"]), None),
    ])
    with st.container(border=True):
        st.markdown("**10 pelanggan terdaftar teratas**")
        if teratas.empty:
            st.caption("Belum ada pembelian dari pelanggan terdaftar pada periode ini.")
        else:
            tabel(teratas)
    with st.container(border=True):
        st.markdown("**Kinerja kurir** (pesanan antar yang dibuat pada periode ini)")
        if kurir.empty:
            st.caption("Belum ada tugas pengantaran pada periode ini.")
        else:
            tabel(kurir)
            st.caption("Waktu antar dihitung dari 'mulai antar' sampai 'sudah sampai', hanya untuk yang berhasil.")

    unduh_bagian({"pelanggan_umum": umum, "pelanggan_teratas": teratas, "kurir": kurir})


# ================= Bagian 5: Stok =================
def bagian_stok():
    d = ambil(tok, "stok", dari, sampai)
    df = ld.tabel_stok(d)
    if df.empty:
        st.info("Tidak ada pergerakan stok pada periode ini.")
        return

    kartu_baris([
        ("➕ Barang masuk", int(df["Masuk"].sum()), None),
        ("🛒 Terjual", int(df["Terjual"].sum()), None),
        ("↩️ Dikembalikan (batal)", int(df["Dikembalikan (batal)"].sum()), None),
        ("➖ Keluar manual", int(df["Keluar manual"].sum()), None),
        ("⚖️ Penyesuaian (selisih)", int(df["Penyesuaian"].sum()), None),
    ])
    with st.container(border=True):
        st.markdown("**Pergerakan stok per produk**")
        tabel(df)
    st.caption("Hanya produk yang bergerak pada periode ini yang tampil. 'Keluar manual' = barang rusak/hilang yang dicatat admin.")
    unduh_bagian({"pergerakan_stok": df})


# ================= Bagian 6: Transaksi =================
def bagian_transaksi():
    mode = st.radio("Tampilan", ["Per transaksi", "Per item barang"], horizontal=True)

    if mode == "Per transaksi":
        d = ambil(tok, "transaksi", dari, sampai)
        df, nama, batas, uang, jumlah = ld.tabel_transaksi(d), "transaksi", 5000, "Total (Rp)", "Item"
    else:
        d = ambil(tok, "detail-item", dari, sampai)
        df, nama, batas, uang, jumlah = ld.tabel_detail_item(d), "detail_item", 20000, "Subtotal (Rp)", "Jumlah"
    dibatasi = d["dibatasi"]

    if df.empty:
        st.info("Belum ada transaksi pada periode ini.")
        return

    f1, f2 = st.columns([2, 3])
    metode = f1.selectbox("Metode bayar", ["Semua", "TUNAI", "QRIS"])
    cari = f2.text_input("Cari (nomor pesanan, pelanggan, barang, ...)", key="cari_trx")
    if metode != "Semua":
        df = df[df["Bayar"] == metode]
    if cari:
        df = df[df.astype(str).agg(" ".join, axis=1).str.contains(cari, case=False, regex=False)]

    kartu_baris([
        ("🧾 Baris" if mode == "Per item barang" else "🧾 Transaksi", len(df), None),
        ("💰 Total", rupiah(df[uang].sum()), None),
        ("📦 Jumlah barang", int(df[jumlah].sum()), None),
    ])
    if df.empty:
        st.info("Tidak ada data yang cocok.")
        return

    with st.container(border=True):
        tabel(df)
    if dibatasi:
        st.warning(f"Hanya {batas:,} baris pertama yang ditampilkan. Persempit periodenya.".replace(",", "."))
    unduh_bagian({nama: df})


# ================= Tampilkan bagian yang dipilih =================
BAGIAN = {
    "📊 Ringkasan": bagian_ringkasan,
    "💊 Produk": bagian_produk,
    "🕒 Waktu": bagian_waktu,
    "👥 Pelanggan & Kurir": bagian_pelanggan,
    "📦 Stok": bagian_stok,
    "🧾 Transaksi": bagian_transaksi,
}

pilihan = st.radio("Bagian laporan", BAGIAN_NAMA, horizontal=True, label_visibility="collapsed")
st.divider()

try:
    BAGIAN[pilihan]()
except api.ApiError as e:
    tampilkan_error(e)