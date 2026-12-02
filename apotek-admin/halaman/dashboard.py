import pandas as pd
import streamlit as st

import api
from util import STATUS_LABEL, rupiah, tampilkan_error, tanggal_indonesia, waktu_wib

nama = st.session_state["user"]["nama"]
st.markdown(
    f"""
    <div class="banner">
      <div class="banner-judul">Selamat datang, {nama} 👋</div>
      <div class="banner-sub">{tanggal_indonesia()} · Ringkasan operasional apotek</div>
    </div>
    """,
    unsafe_allow_html=True,
)

_, kol_tombol = st.columns([6, 1])
kol_tombol.button("🔄 Segarkan", use_container_width=True)

try:
    d = api.get("/admin/dashboard")
    terbaru = api.get("/admin/pesanan", params={"page": 1})["data"][:8]
    bulan = api.get("/admin/laporan/bulanan")
except api.ApiError as e:
    tampilkan_error(e)
    st.stop()

pj, p, sm = d["penjualan_hari_ini"], d["pesanan"], d["stok_menipis"]

# ---------- Kartu ringkasan ----------
kartu = [
    ("💰 Penjualan hari ini", rupiah(pj["total"])),
    ("🧾 Pesanan terbayar hari ini", pj["jumlah_pesanan"]),
    ("⏳ Perlu diproses", p["menunggu_konfirmasi"] + p["diproses"]),
    ("📦 Stok menipis", sm["jumlah"]),
]
for kolom, (label, nilai) in zip(st.columns(4), kartu):
    with kolom:
        with st.container(border=True):
            st.metric(label, nilai)

# ---------- Grafik + status ----------
kiri, kanan = st.columns([2, 1])

with kiri:
    with st.container(border=True):
        st.markdown("**Penjualan 7 hari terakhir**")
        seri = d.get("penjualan_7_hari")
        if seri:
            df = pd.DataFrame(seri)
            df.index = pd.to_datetime(df["tanggal"])
            st.bar_chart(df["total"], color="#0F9D8A", height=260)
        else:
            st.info("Perbarui DashboardController di Laravel untuk menampilkan grafik.")

with kanan:
    with st.container(border=True):
        st.markdown("**Pesanan berjalan**")
        for kunci, label in [
            ("menunggu_konfirmasi", "🟡 Menunggu konfirmasi"),
            ("diproses", "🔵 Diproses"),
            ("siap_diambil", "🟣 Siap diambil"),
            ("dalam_pengiriman", "🚚 Dalam pengiriman"),
        ]:
            a, b = st.columns([4, 1])
            a.write(label)
            b.markdown(f"**{p[kunci]}**")
        st.divider()
        if d["perlu_ditugaskan"] > 0:
            st.warning(f"{d['perlu_ditugaskan']} pesanan antar belum ada kurirnya")
        else:
            st.success("Semua pesanan antar sudah ada kurirnya")
        if d["tunai_menunggu_dibayar"] > 0:
            st.warning(f"{d['tunai_menunggu_dibayar']} pesanan tunai menunggu pembayaran")
        else:
            st.success("Tidak ada pesanan tunai menunggu")

# ---------- Stok menipis + produk terlaris ----------
kiri, kanan = st.columns(2)

with kiri:
    with st.container(border=True):
        st.markdown(f"**Stok menipis** (tersedia ≤ {sm['batas']})")
        if sm["produk"]:
            df = pd.DataFrame(sm["produk"])[["nama_produk", "stok", "stok_reservasi", "stok_tersedia"]]
            df.columns = ["Produk", "Stok fisik", "Direservasi", "Tersedia"]
            st.dataframe(
                df,
                hide_index=True,
                use_container_width=True,
                column_config={
                    "Tersedia": st.column_config.ProgressColumn(
                        "Tersedia", min_value=0, max_value=sm["batas"], format="%d"
                    )
                },
            )
        else:
            st.success("Tidak ada produk dengan stok menipis.")

with kanan:
    with st.container(border=True):
        st.markdown("**Produk terlaris bulan ini**")
        terlaris = bulan["produk_terlaris"]
        if terlaris:
            df = pd.DataFrame(terlaris)[["nama_produk", "terjual", "omzet"]]
            df["terjual"] = df["terjual"].astype(int)
            df["omzet"] = df["omzet"].astype(float).map(rupiah)
            df.columns = ["Produk", "Terjual", "Omzet"]
            st.dataframe(
                df,
                hide_index=True,
                use_container_width=True,
                column_config={
                    "Terjual": st.column_config.ProgressColumn(
                        "Terjual", min_value=0, max_value=int(df["Terjual"].max()), format="%d"
                    )
                },
            )
        else:
            st.info("Belum ada penjualan bulan ini.")

# ---------- Pesanan terbaru ----------
with st.container(border=True):
    st.markdown("**Pesanan terbaru**")
    if terbaru:
        df = pd.DataFrame(
            [
                {
                    "No. Pesanan": o["nomor_pesanan"],
                    "Pelanggan": o["user"]["nama"],
                    "Metode": f"{o['metode_pemenuhan']} · {o['metode_pembayaran']}",
                    "Total": rupiah(o["total"]),
                    "Status": STATUS_LABEL.get(o["status_pesanan"], o["status_pesanan"]),
                    "_waktu": o["waktu_pesan"],
                }
                for o in terbaru
            ]
        )
        df["Waktu"] = waktu_wib(df.pop("_waktu"))
        st.dataframe(df, hide_index=True, use_container_width=True)
    else:
        st.info("Belum ada pesanan.")