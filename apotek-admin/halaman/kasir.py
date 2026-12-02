import streamlit as st

import api
from util import rupiah, tampilkan_error, waktu_satu

NAMA_APOTEK = "APOTEK"

st.title("🛒 Kasir")
st.session_state.setdefault("keranjang", {})  # {produk_id: {nama, harga, tersedia}}
st.session_state.setdefault("uang_diterima", 0.0)


# ================= Data produk (di-cache sebentar supaya tidak lambat) =================
@st.cache_data(ttl=15, show_spinner=False)
def cari_produk(token, q):
    # token ikut jadi kunci cache supaya hasil tiap sesi login terpisah
    return api.get("/admin/produk", params={"q": q, "aktif": 1})["data"]


# ================= Callback: dijalankan SEBELUM skrip diulang =================
def tambah(pid, nama, harga, tersedia):
    keranjang = st.session_state["keranjang"]
    kunci = f"qty_{pid}"
    if pid in keranjang:
        st.session_state[kunci] = min(int(st.session_state.get(kunci, 1)) + 1, tersedia)
    else:
        keranjang[pid] = {"nama": nama, "harga": harga, "tersedia": tersedia}
        st.session_state[kunci] = 1


def hapus(pid):
    st.session_state["keranjang"].pop(pid, None)
    st.session_state.pop(f"qty_{pid}", None)


def kosongkan():
    for pid in list(st.session_state["keranjang"]):
        hapus(pid)


def set_uang(nilai):
    st.session_state["uang_diterima"] = nilai


def tutup_struk():
    st.session_state.pop("struk", None)


def selesaikan(pelanggan_id):
    keranjang = st.session_state["keranjang"]
    metode = st.session_state.get("metode_bayar", "TUNAI")
    body = {
        "metode_pembayaran": metode,
        "items": [{"produk_id": pid, "jumlah": int(st.session_state[f"qty_{pid}"])} for pid in keranjang],
    }
    if metode == "TUNAI":
        body["uang_diterima"] = float(st.session_state.get("uang_diterima", 0))
    else:
        body["konfirmasi_qris"] = bool(st.session_state.get("konfirmasi_qris", False))
    if pelanggan_id:
        body["pelanggan_id"] = pelanggan_id

    try:
        hasil = api.post("/admin/penjualan-langsung", json=body)
    except api.ApiError as e:
        st.session_state["kasir_error"] = e  # ditampilkan di badan halaman
        return

    st.session_state["struk"] = hasil
    kosongkan()
    st.session_state["uang_diterima"] = 0.0
    st.session_state["konfirmasi_qris"] = False
    cari_produk.clear()  # stok berubah, buang cache


def teks_struk(s):
    lebar = 34
    garis = "-" * lebar

    def baris2(kiri, kanan):
        return kiri.ljust(lebar - 14) + kanan.rjust(14)

    isi = [
        NAMA_APOTEK.center(lebar), garis,
        f"No   : {s['nomor_pesanan']}",
        f"Waktu: {waktu_satu(s['waktu_pesan'])} WIB",
        f"Kasir: {st.session_state['user']['nama']}",
        f"Beli : {s['user']['nama']}", garis,
    ]
    for d in s["detail"]:
        isi.append(d["produk"]["nama_produk"])
        isi.append(baris2(f"  {d['jumlah']} x {rupiah(d['harga_satuan'])}", rupiah(d["subtotal"])))
    isi += [garis, baris2("TOTAL", rupiah(s["total"]))]
    if s.get("uang_diterima") is not None:
        isi += [baris2("Tunai", rupiah(s["uang_diterima"])), baris2("Kembali", rupiah(s["kembalian"]))]
    else:
        isi.append("Bayar: QRIS")
    isi += [garis, "Terima kasih".center(lebar)]
    return "\n".join(isi)


# ================= Pesan & struk =================
err = st.session_state.pop("kasir_error", None)
if err:
    tampilkan_error(err)

struk = st.session_state.get("struk")
if struk:
    with st.container(border=True):
        st.success(f"Penjualan {struk['nomor_pesanan']} selesai ✅")
        st.code(teks_struk(struk), language=None)
        k1, k2 = st.columns(2)
        k1.download_button("⬇️ Unduh struk (.txt)", teks_struk(struk), file_name=f"{struk['nomor_pesanan']}.txt")
        k2.button("Tutup struk", on_click=tutup_struk)

# ================= Tata letak =================
kiri, kanan = st.columns([3, 2], gap="large")

# ---------- Kiri: cari produk ----------
with kiri:
    q = st.text_input("🔍 Cari produk", placeholder="Ketik nama atau kode produk")
    try:
        produk = cari_produk(st.session_state["token"], q)
    except api.ApiError as e:
        tampilkan_error(e)
        st.stop()

    if not produk:
        st.info("Produk tidak ditemukan.")
    for p in produk:
        tersedia = p["stok_tersedia"]
        with st.container(border=True):
            c1, c2, c3 = st.columns([5, 2, 1])
            c1.markdown(f"**{p['nama_produk']}**  \n{p['kode_produk']} · {p['satuan']}")
            c2.markdown(f"{rupiah(p['harga'])}  \n" + (f"Stok {tersedia}" if tersedia > 0 else "❌ Habis"))
            c3.button(
                "➕", key=f"tambah_{p['id']}", disabled=tersedia <= 0,
                on_click=tambah, args=(p["id"], p["nama_produk"], float(p["harga"]), tersedia),
            )

# ---------- Kanan: keranjang & pembayaran ----------
with kanan:
    with st.container(border=True):
        st.markdown("**🧺 Keranjang**")
        keranjang = st.session_state["keranjang"]
        if not keranjang:
            st.caption("Keranjang kosong. Klik ➕ pada produk.")

        total = 0.0
        for pid, it in keranjang.items():
            kunci = f"qty_{pid}"
            maks = max(int(it["tersedia"]), 1)
            # Jaga nilai tetap valid SEBELUM widget dibuat
            st.session_state[kunci] = min(max(int(st.session_state.get(kunci, 1)), 1), maks)

            st.write(f"**{it['nama']}**")
            a, b, c = st.columns([2, 3, 1])
            qty = a.number_input("Jumlah", min_value=1, max_value=maks, step=1, key=kunci, label_visibility="collapsed")
            b.write(f"× {rupiah(it['harga'])} = **{rupiah(it['harga'] * qty)}**")
            c.button("🗑️", key=f"hapus_{pid}", on_click=hapus, args=(pid,))
            total += it["harga"] * qty

        if keranjang:
            st.divider()
            st.metric("Total", rupiah(total))

            metode = st.radio("Pembayaran", ["TUNAI", "QRIS"], horizontal=True, key="metode_bayar")

            pelanggan_id = None
            with st.expander("👤 Pembeli terdaftar (opsional)"):
                cari_p = st.text_input("Cari nama pelanggan", key="cari_pembeli")
                if cari_p:
                    try:
                        data_p = api.get("/admin/pengguna", params={"role": "PELANGGAN", "q": cari_p})["data"]
                    except api.ApiError as e:
                        tampilkan_error(e)
                        data_p = []
                    data_p = [u for u in data_p if u["email"] != "umum@apotek.local"]
                    if data_p:
                        nama_p = {u["id"]: f"{u['nama']} ({u['email']})" for u in data_p}
                        pelanggan_id = st.selectbox("Pilih pelanggan", list(nama_p), format_func=nama_p.get)
                    else:
                        st.caption("Tidak ditemukan.")
                else:
                    st.caption("Kosongkan untuk Pelanggan Umum.")

            if metode == "TUNAI":
                u1, u2 = st.columns([3, 2])
                uang = u1.number_input("Uang diterima (Rp)", min_value=0.0, step=1000.0, key="uang_diterima")
                u2.write("")
                u2.button("Uang pas", on_click=set_uang, args=(float(total),))
                if uang >= total:
                    st.success(f"Kembalian: {rupiah(uang - total)}")
                    siap = True
                else:
                    st.warning(f"Kurang {rupiah(total - uang)}")
                    siap = False
            else:
                st.info("Pastikan pembayaran QRIS sudah masuk sebelum menyelesaikan.")
                siap = st.checkbox("Pembayaran QRIS sudah saya terima", key="konfirmasi_qris")

            st.button(
                "✅ Selesaikan penjualan", type="primary", use_container_width=True,
                disabled=not siap, on_click=selesaikan, args=(pelanggan_id,),
            )
            st.button("Kosongkan keranjang", use_container_width=True, on_click=kosongkan)