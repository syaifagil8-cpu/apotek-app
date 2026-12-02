import pandas as pd
import streamlit as st

import api
from util import (
    STATUS_BAYAR, STATUS_LABEL, STATUS_PENGIRIMAN,
    flash, rupiah, tampilkan_error, tampilkan_flash, waktu_satu, waktu_wib,
)

st.title("🧾 Pesanan")
tampilkan_flash()


# ================= Fungsi bantu =================
def jalankan(fungsi, pesan):
    """Panggil API. Sukses -> flash + rerun. Gagal -> tampilkan pesan dari Laravel."""
    try:
        fungsi()
    except api.ApiError as e:
        tampilkan_error(e)
    else:
        flash(pesan)
        st.rerun()


def set_status(oid, status, pesan, alasan=None):
    body = {"status": status}
    if alasan:
        body["alasan"] = alasan
    jalankan(lambda: api.patch(f"/admin/pesanan/{oid}/status", json=body), pesan)


def set_status_pengiriman(pid, status, pesan):
    jalankan(lambda: api.patch(f"/pengiriman/{pid}/status", json={"status": status}), pesan)


def form_tunai(oid, pb):
    with st.form(f"tunai_{oid}"):
        st.write("💵 **Terima pembayaran tunai**")
        uang = st.number_input(
            "Nominal diterima (Rp), harus sama dengan total",
            min_value=0.0, value=float(pb["jumlah"]), step=500.0,
        )
        kirim = st.form_submit_button("Catat pembayaran", type="primary")
    if kirim:
        jalankan(
            lambda: api.post(f"/admin/pembayaran/{pb['id']}/konfirmasi-tunai", json={"jumlah_diterima": uang}),
            "Pembayaran tunai dicatat.",
        )


def blok_pengiriman(o, pg):
    oid, pid, sp = o["id"], pg["id"], pg["status_pengiriman"]
    kurir = pg["karyawan"]["nama"] if pg.get("karyawan") else "belum ada"
    st.write(f"{STATUS_PENGIRIMAN[sp]} · kurir: **{kurir}**")

    # Tugaskan / ganti kurir
    if o["status_pesanan"] == "DIPROSES" and sp in ("MENUNGGU_PENUGASAN", "DITUGASKAN", "GAGAL"):
        try:
            karyawan = api.get("/admin/pengguna", params={"role": "KARYAWAN", "aktif": 1})["data"]
        except api.ApiError as e:
            tampilkan_error(e)
            return
        if not karyawan:
            st.warning("Belum ada karyawan. Buat dulu lewat API `POST /admin/pengguna`.")
        else:
            nama = {k["id"]: k["nama"] for k in karyawan}
            with st.form(f"tugas_{oid}"):
                pilih = st.selectbox("Pilih kurir", list(nama), format_func=nama.get)
                kirim = st.form_submit_button("Ganti kurir" if sp == "DITUGASKAN" else "Tugaskan", type="primary")
            if kirim:
                jalankan(
                    lambda: api.post(f"/admin/pesanan/{oid}/pengiriman/tugaskan", json={"karyawan_id": pilih}),
                    "Kurir ditugaskan.",
                )

    if sp == "DITUGASKAN":
        if st.button("🚚 Mulai antar", key=f"mulai_{pid}"):
            set_status_pengiriman(pid, "DALAM_PENGIRIMAN", "Pengiriman dimulai.")

    if sp == "DALAM_PENGIRIMAN":
        c1, c2 = st.columns(2)
        if c1.button("✅ Sudah sampai", type="primary", key=f"sampai_{pid}"):
            set_status_pengiriman(pid, "TERKIRIM", "Pesanan ditandai terkirim.")
        if c2.button("⚠️ Gagal antar", key=f"gagal_{pid}"):
            set_status_pengiriman(pid, "GAGAL", "Pengiriman ditandai gagal. Pesanan kembali ke Diproses.")


def tindakan(o, pb, pg):
    oid, status = o["id"], o["status_pesanan"]
    antar = o["metode_pemenuhan"] == "ANTAR"
    tunai = o["metode_pembayaran"] == "TUNAI"
    lunas = pb["status_pembayaran"] == "BERHASIL"

    if status == "MENUNGGU_KONFIRMASI":
        if tunai:
            st.info("Pesanan tunai menunggu diperiksa.")
            if st.button("✅ Proses pesanan", type="primary", key=f"proses_{oid}"):
                set_status(oid, "DIPROSES", "Pesanan diproses.")
        else:
            st.info("Menunggu pembayaran QRIS. Otomatis diproses begitu pembayaran terkonfirmasi.")

    elif status == "DIPROSES":
        if antar:
            blok_pengiriman(o, pg)
        elif st.button("📦 Tandai siap diambil", type="primary", key=f"siap_{oid}"):
            set_status(oid, "SIAP_DIAMBIL", "Pesanan siap diambil.")

    elif status == "SIAP_DIAMBIL":
        if lunas:
            if st.button("🏁 Selesai (sudah diambil)", type="primary", key=f"selesai_{oid}"):
                set_status(oid, "SELESAI", "Pesanan selesai.")
        else:
            st.caption("Pesanan tunai selesai otomatis begitu pembayaran dicatat.")
            form_tunai(oid, pb)

    elif status == "DALAM_PENGIRIMAN":
        blok_pengiriman(o, pg)
        if tunai and not lunas:
            form_tunai(oid, pb)

    else:
        st.caption("Pesanan sudah ditutup. Tidak ada tindakan lagi.")

    # Pembatalan
    if status in ("MENUNGGU_KONFIRMASI", "DIPROSES", "SIAP_DIAMBIL", "DALAM_PENGIRIMAN"):
        with st.expander("❌ Batalkan pesanan"):
            alasan = st.text_input("Alasan pembatalan", key=f"alasan_{oid}")
            yakin = st.checkbox("Saya yakin membatalkan pesanan ini", key=f"yakin_{oid}")
            if lunas:
                st.warning("Pesanan sudah dibayar. Stok dikembalikan otomatis, tetapi uang harus dikembalikan manual.")
            if st.button("Batalkan pesanan", disabled=not yakin, key=f"batal_{oid}"):
                set_status(oid, "DIBATALKAN", "Pesanan dibatalkan.", alasan or None)


def detail(o):
    antar = o["metode_pemenuhan"] == "ANTAR"
    pb = o["pembayaran"][-1]
    pg = o.get("pengiriman")

    st.subheader(f"{o['nomor_pesanan']} · {STATUS_LABEL[o['status_pesanan']]}")
    st.caption(f"Dipesan {waktu_satu(o['waktu_pesan'])} WIB")

    kiri, kanan = st.columns(2)
    with kiri:
        with st.container(border=True):
            st.markdown("**Pelanggan & barang**")
            st.write(f"👤 {o['user']['nama']} · 📞 {o['user']['no_telepon'] or '-'}")
            st.write("🛍️ Diantar" if antar else "🛍️ Ambil di apotek")
            if antar:
                st.write(f"📍 {o['alamat_pengiriman']}")
            df = pd.DataFrame(
                [
                    {
                        "Produk": d["produk"]["nama_produk"],
                        "Jumlah": d["jumlah"],
                        "Harga": rupiah(d["harga_satuan"]),
                        "Subtotal": rupiah(d["subtotal"]),
                    }
                    for d in o["detail"]
                ]
            )
            st.dataframe(df, hide_index=True, use_container_width=True)
            subtotal = sum(float(d["subtotal"]) for d in o["detail"])
            ongkir = float(o.get("ongkir") or 0)
            st.write(f"Subtotal produk: {rupiah(subtotal)}")
            if antar:
                st.write(f"Ongkos kirim: {rupiah(ongkir) if ongkir > 0 else 'Gratis'}")
            st.markdown(f"**Total: {rupiah(o['total'])}**")

    with kanan:
        with st.container(border=True):
            st.markdown("**Pembayaran**")
            st.write(f"{o['metode_pembayaran']} · {STATUS_BAYAR[pb['status_pembayaran']]} · {rupiah(pb['jumlah'])}")
            if pb["referensi_pembayaran"]:
                st.caption(f"Ref: {pb['referensi_pembayaran']}")
            if pb["waktu_bayar"]:
                st.caption(f"Dibayar {waktu_satu(pb['waktu_bayar'])} WIB")
        with st.container(border=True):
            st.markdown("**Tindakan**")
            tindakan(o, pb, pg)


# ================= Daftar =================
f1, f2, f3, f4 = st.columns([3, 2, 2, 2])
q = f1.text_input("Cari nomor pesanan", placeholder="mis. APT261022")
status = f2.selectbox(
    "Status", [None] + list(STATUS_LABEL),
    format_func=lambda s: "Semua" if s is None else STATUS_LABEL[s],
)
pemenuhan = f3.selectbox(
    "Pemenuhan", [None, "ANTAR", "AMBIL"],
    format_func=lambda m: "Semua" if m is None else m.title(),
)
tanggal = f4.date_input("Tanggal", value=None)

halaman = st.session_state.get("hal_pesanan", 1)
params = {"page": halaman}
if q:
    params["q"] = q
if status:
    params["status"] = status
if pemenuhan:
    params["metode_pemenuhan"] = pemenuhan
if tanggal:
    params["tanggal"] = tanggal.isoformat()

try:
    data = api.get("/admin/pesanan", params=params)
except api.ApiError as e:
    tampilkan_error(e)
    st.stop()

last = max(data["last_page"], 1)
if halaman > last:
    st.session_state["hal_pesanan"] = 1
    st.rerun()

rows = data["data"]
if not rows:
    st.info("Tidak ada pesanan yang cocok.")
    st.stop()

df = pd.DataFrame(
    [
        {
            "No. Pesanan": o["nomor_pesanan"],
            "Pelanggan": o["user"]["nama"],
            "Pemenuhan": "Antar" if o["metode_pemenuhan"] == "ANTAR" else "Ambil",
            "Bayar": f"{o['metode_pembayaran']} · {STATUS_BAYAR[o['pembayaran'][-1]['status_pembayaran']]}",
            "Total": rupiah(o["total"]),
            "Status": STATUS_LABEL[o["status_pesanan"]],
            "_waktu": o["waktu_pesan"],
        }
        for o in rows
    ]
)
df["Waktu"] = waktu_wib(df.pop("_waktu"))
st.dataframe(df, hide_index=True, use_container_width=True)
st.caption(f"Total {data['total']} pesanan.")

if last > 1:
    st.number_input("Halaman", min_value=1, max_value=last, key="hal_pesanan")

# ================= Pilih & kelola =================
pilihan = {o["id"]: o for o in rows}
if st.session_state.get("pilih_pesanan") not in pilihan:
    st.session_state.pop("pilih_pesanan", None)  # pesanan terpilih sudah tidak ada di daftar

id_pilih = st.selectbox(
    "Buka detail pesanan", list(pilihan), key="pilih_pesanan",
    format_func=lambda i: f"{pilihan[i]['nomor_pesanan']} · {pilihan[i]['user']['nama']} · {STATUS_LABEL[pilihan[i]['status_pesanan']]}",
)
st.caption("Jika status berubah dan tidak lagi cocok dengan filter, pesanan akan hilang dari daftar. Pilih filter 'Semua' untuk tetap melihatnya.")

try:
    o = api.get(f"/admin/pesanan/{id_pilih}")
except api.ApiError as e:
    tampilkan_error(e)
    st.stop()

st.divider()
detail(o)