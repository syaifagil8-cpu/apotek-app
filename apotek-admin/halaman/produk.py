import pandas as pd
import streamlit as st

import api
from util import JENIS_LABEL, flash, rupiah, tampilkan_error, tampilkan_flash, waktu_wib

st.title("💊 Produk & Stok")
tampilkan_flash()

try:
    kategori = api.get("/admin/kategori")
except api.ApiError as e:
    tampilkan_error(e)
    st.stop()

nama_kategori = {k["id"]: k["nama_kategori"] for k in kategori}
kategori_aktif = [k for k in kategori if k["aktif"]]


# ---------- Panel kelola (muncul setelah baris produk diklik) ----------
def form_edit(p):
    ids = list(nama_kategori)
    with st.form(f"edit_{p['id']}"):
        nama = st.text_input("Nama produk", p["nama_produk"])
        kode = st.text_input("Kode produk", p["kode_produk"])
        kat = st.selectbox(
            "Kategori", ids, index=ids.index(p["kategori_id"]), format_func=lambda i: nama_kategori[i]
        )
        deskripsi = st.text_area("Deskripsi", p["deskripsi"] or "")
        harga = st.number_input("Harga (Rp)", min_value=0.0, value=float(p["harga"]), step=500.0)
        satuan = st.text_input("Satuan", p["satuan"])
        aktif = st.checkbox("Produk aktif (tampil di aplikasi pelanggan)", value=p["aktif"])
        simpan = st.form_submit_button("💾 Simpan perubahan", type="primary")

    if simpan:
        try:
            api.put(
                f"/admin/produk/{p['id']}",
                json={
                    "nama_produk": nama, "kode_produk": kode, "kategori_id": kat,
                    "deskripsi": deskripsi, "harga": harga, "satuan": satuan, "aktif": aktif,
                },
            )
        except api.ApiError as e:
            tampilkan_error(e)
        else:
            flash(f"Produk '{nama}' diperbarui.")
            st.rerun()


def panel_stok(p):
    st.markdown(
        f"Stok fisik **{p['stok']}** · Direservasi **{p['stok_reservasi']}** · Tersedia **{p['stok_tersedia']}**"
    )
    # Radio ada DI LUAR form, supaya ganti pilihan langsung mengubah isi form di bawahnya
    jenis = st.radio(
        "Jenis perubahan", list(JENIS_LABEL), horizontal=True,
        format_func=JENIS_LABEL.get, key=f"jenis_{p['id']}",
    )
    with st.form(f"stok_{p['id']}_{jenis}", clear_on_submit=True):
        if jenis == "PENYESUAIAN":
            nilai = st.number_input("Stok baru (hasil hitung fisik)", min_value=0, value=int(p["stok"]), step=1)
        else:
            nilai = st.number_input("Jumlah", min_value=1, value=1, step=1)
        ket = st.text_input("Keterangan (opsional)", placeholder="mis. Barang datang dari supplier")
        simpan = st.form_submit_button("Simpan stok", type="primary")

    if simpan:
        payload = {"jenis": jenis, ("stok_baru" if jenis == "PENYESUAIAN" else "jumlah"): int(nilai)}
        if ket:
            payload["keterangan"] = ket
        try:
            api.post(f"/admin/produk/{p['id']}/stok", json=payload)
        except api.ApiError as e:
            tampilkan_error(e)
        else:
            flash("Stok diperbarui.")
            st.rerun()


tab_daftar, tab_tambah, tab_riwayat = st.tabs(["📋 Daftar produk", "➕ Tambah produk", "🕘 Riwayat stok"])

# ---------- Tab 1: daftar ----------
with tab_daftar:
    f1, f2, f3, f4 = st.columns([3, 2, 2, 2])
    q = f1.text_input("Cari nama / kode", placeholder="mis. paracetamol")
    pilih_kat = f2.selectbox(
        "Kategori", [None] + list(nama_kategori),
        format_func=lambda i: "Semua" if i is None else nama_kategori[i],
    )
    status = f3.selectbox("Status", ["Semua", "Aktif", "Nonaktif"])
    menipis = f4.checkbox("Hanya stok menipis")

    halaman = st.session_state.get("hal_produk", 1)
    params = {"page": halaman}
    if q:
        params["q"] = q
    if pilih_kat:
        params["kategori_id"] = pilih_kat
    if status != "Semua":
        params["aktif"] = 1 if status == "Aktif" else 0
    if menipis:
        params["stok_menipis"] = 1

    try:
        data = api.get("/admin/produk", params=params)
    except api.ApiError as e:
        tampilkan_error(e)
        st.stop()

    last = max(data["last_page"], 1)
    if halaman > last:  # filter berubah, halaman lama sudah tidak ada
        st.session_state["hal_produk"] = 1
        st.rerun()

    rows = data["data"]
    if not rows:
        st.info("Tidak ada produk yang cocok.")
    else:
        df = pd.DataFrame(
            [
                {
                    "Kode": r["kode_produk"],
                    "Produk": r["nama_produk"],
                    "Kategori": r["kategori"]["nama_kategori"],
                    "Harga": rupiah(r["harga"]),
                    "Stok": r["stok"],
                    "Direservasi": r["stok_reservasi"],
                    "Tersedia": r["stok_tersedia"],
                    "Satuan": r["satuan"],
                    "Status": "Aktif" if r["aktif"] else "Nonaktif",
                }
                for r in rows
            ]
        )
        event = st.dataframe(
            df, hide_index=True, use_container_width=True,
            on_select="rerun", selection_mode="single-row", key="tabel_produk",
        )
        st.caption(f"Total {data['total']} produk · klik satu baris untuk mengelola")

        if last > 1:
            st.number_input("Halaman", min_value=1, max_value=last, key="hal_produk")

        terpilih = event.selection.rows
        if terpilih:
            p = rows[terpilih[0]]
            st.divider()
            st.subheader(f"Kelola: {p['nama_produk']}")
            kiri, kanan = st.columns(2)
            with kiri:
                with st.container(border=True):
                    st.markdown("**Data produk**")
                    form_edit(p)
            with kanan:
                with st.container(border=True):
                    st.markdown("**Stok**")
                    panel_stok(p)

# ---------- Tab 2: tambah ----------
with tab_tambah:
    if not kategori_aktif:
        st.warning("Belum ada kategori aktif. Buat kategori terlebih dahulu.")
    else:
        with st.form("form_tambah"):
            c1, c2 = st.columns(2)
            nama = c1.text_input("Nama produk *")
            kode = c2.text_input("Kode produk *", placeholder="mis. OBT-003")
            kat = c1.selectbox(
                "Kategori *", [k["id"] for k in kategori_aktif], format_func=lambda i: nama_kategori[i]
            )
            satuan = c2.text_input("Satuan *", value="pcs")
            harga = c1.number_input("Harga (Rp) *", min_value=0.0, step=500.0)
            stok = c2.number_input("Stok awal", min_value=0, step=1)
            deskripsi = st.text_area("Deskripsi")
            aktif = st.checkbox("Aktif (tampil di aplikasi pelanggan)", value=True)
            kirim = st.form_submit_button("Simpan produk", type="primary")

        if kirim:
            try:
                hasil = api.post(
                    "/admin/produk",
                    json={
                        "nama_produk": nama, "kode_produk": kode, "kategori_id": kat,
                        "satuan": satuan, "harga": harga, "stok": int(stok),
                        "deskripsi": deskripsi, "aktif": aktif,
                    },
                )
            except api.ApiError as e:
                tampilkan_error(e)
            else:
                flash(f"Produk '{hasil['nama_produk']}' ditambahkan.")
                st.rerun()

# ---------- Tab 3: riwayat ----------
with tab_riwayat:
    jenis_f = st.selectbox(
        "Jenis", [None] + list(JENIS_LABEL),
        format_func=lambda j: "Semua" if j is None else JENIS_LABEL[j], key="filter_jenis",
    )
    try:
        m = api.get("/admin/mutasi-stok", params={"jenis": jenis_f} if jenis_f else None)
    except api.ApiError as e:
        tampilkan_error(e)
        st.stop()

    if not m["data"]:
        st.info("Belum ada riwayat.")
    else:
        df = pd.DataFrame(
            [
                {
                    "_waktu": x["created_at"],
                    "Produk": x["produk"]["nama_produk"],
                    "Jenis": JENIS_LABEL[x["jenis_mutasi"]],
                    "Jumlah": x["jumlah"],
                    "Stok": f"{x['stok_sebelum']} → {x['stok_sesudah']}",
                    "Oleh": x["user"]["nama"] if x["user"] else "Sistem",
                    "Keterangan": x["keterangan"] or "",
                }
                for x in m["data"]
            ]
        )
        df.insert(0, "Waktu", waktu_wib(df.pop("_waktu")))
        st.dataframe(df, hide_index=True, use_container_width=True)
        st.caption(f"Menampilkan {len(df)} dari {m['total']} catatan terbaru.")