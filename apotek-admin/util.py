from datetime import datetime

import pandas as pd
import streamlit as st

import api

HARI = ["Senin", "Selasa", "Rabu", "Kamis", "Jumat", "Sabtu", "Minggu"]
BULAN = ["Januari", "Februari", "Maret", "April", "Mei", "Juni", "Juli",
         "Agustus", "September", "Oktober", "November", "Desember"]

STATUS_LABEL = {
    "MENUNGGU_KONFIRMASI": "🟡 Menunggu",
    "DIPROSES": "🔵 Diproses",
    "SIAP_DIAMBIL": "🟣 Siap diambil",
    "DALAM_PENGIRIMAN": "🚚 Dikirim",
    "SELESAI": "🟢 Selesai",
    "DIBATALKAN": "🔴 Batal",
}

JENIS_LABEL = {
    "MASUK": "➕ Barang masuk",
    "KELUAR": "➖ Barang keluar / rusak",
    "PENYESUAIAN": "⚖️ Penyesuaian (stok opname)",
}

STATUS_PENGIRIMAN = {
    "MENUNGGU_PENUGASAN": "⏳ Menunggu penugasan",
    "DITUGASKAN": "📌 Ditugaskan",
    "DALAM_PENGIRIMAN": "🚚 Dalam pengiriman",
    "TERKIRIM": "✅ Terkirim",
    "GAGAL": "⚠️ Gagal",
}

STATUS_BAYAR = {
    "MENUNGGU": "🟡 Menunggu",
    "BERHASIL": "🟢 Berhasil",
    "GAGAL": "🔴 Gagal",
    "DIBATALKAN": "⚪ Dibatalkan",
}


def waktu_satu(teks):
    """Satu teks waktu UTC dari API -> 'dd/mm jj:mm' WIB."""
    return waktu_wib(pd.Series([teks])).iloc[0]


def flash(pesan):
    """Simpan pesan sukses untuk ditampilkan setelah st.rerun()."""
    st.session_state["flash"] = pesan


def tampilkan_flash():
    pesan = st.session_state.pop("flash", None)
    if pesan:
        st.success(pesan)


def rupiah(nilai):
    """12500 -> 'Rp 12.500'"""
    return "Rp " + f"{float(nilai):,.0f}".replace(",", ".")


def tanggal_indonesia(dt=None):
    dt = dt or datetime.now()
    return f"{HARI[dt.weekday()]}, {dt.day} {BULAN[dt.month - 1]} {dt.year}"


def waktu_wib(seri):
    """Teks waktu UTC dari API -> 'dd/mm jj:mm' zona WIB."""
    return pd.to_datetime(seri, utc=True).dt.tz_convert("Asia/Jakarta").dt.strftime("%d/%m %H:%M")


def tampilkan_error(e: api.ApiError):
    """401 -> kembali ke login. Selain itu tampilkan pesan / semua error validasi."""
    if e.status == 401:
        st.session_state.clear()
        st.rerun()
    if e.errors:
        for daftar in e.errors.values():
            for pesan in daftar:
                st.error(pesan)
    else:
        st.error(e.message)


def terapkan_gaya():
    st.markdown(
        """
        <style>
          .block-container { padding-top: 2rem; max-width: 1300px; }
          .banner {
            background: linear-gradient(135deg, #0F9D8A 0%, #0B6E63 100%);
            color: white; padding: 1.4rem 1.6rem; border-radius: 16px; margin-bottom: 1rem;
          }
          .banner-judul { font-size: 1.6rem; font-weight: 700; }
          .banner-sub { opacity: .85; margin-top: .2rem; }
          div[data-testid="stMetricValue"] { font-size: 1.8rem; font-weight: 700; }
          div[data-testid="stMetricLabel"] p { font-size: .85rem; color: #6B7280; }
          div[data-testid="stVerticalBlockBorderWrapper"] { border-radius: 14px; background: white; }
        </style>
        """,
        unsafe_allow_html=True,
    )