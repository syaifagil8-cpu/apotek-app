import secrets

import pandas as pd
import streamlit as st

import api
from util import flash, tampilkan_error, tampilkan_flash

st.title("👥 Pengguna")
tampilkan_flash()

SAYA = st.session_state["user"]["id"]
PERAN_LABEL = {"ADMIN": "Admin", "KARYAWAN": "Karyawan (kurir)", "PELANGGAN": "Pelanggan"}
PERAN_STAF = ["KARYAWAN", "ADMIN"]


# ================= Fungsi bantu =================
def sandi_acak():
    return secrets.token_urlsafe(9)  # ±12 karakter, sulit ditebak


def jalankan(fungsi, pesan):
    """Panggil API. Sukses -> flash + rerun. Gagal -> tampilkan pesan dari Laravel."""
    try:
        fungsi()
    except api.ApiError as e:
        tampilkan_error(e)
    else:
        flash(pesan)
        st.rerun()


def tutup_sandi():
    st.session_state.pop("sandi_baru", None)


def tampilkan_sandi_baru(nama, email, sandi):
    """Simpan password untuk ditampilkan SEKALI setelah halaman digambar ulang."""
    st.session_state["sandi_baru"] = {"nama": nama, "email": email, "sandi": sandi}
    st.rerun()


def tabel_pengguna(rows, pelanggan=False):
    df = pd.DataFrame(
        [
            {
                "Nama": u["nama"],
                "Email": u["email"],
                "Telepon": u["no_telepon"] or "-",
                "Peran": PERAN_LABEL.get(u["role"], u["role"]),
                "Status": "Aktif" if u["aktif"] else "⛔ Nonaktif",
                **({"Jumlah pesanan": u["pesanan_count"]} if pelanggan else {}),
                "_dibuat": u["created_at"],
            }
            for u in rows
        ]
    )
    df["Terdaftar"] = pd.to_datetime(df.pop("_dibuat"), utc=True).dt.tz_convert("Asia/Jakarta").dt.strftime("%d/%m/%Y")
    st.dataframe(df, hide_index=True, use_container_width=True)


def blok_status(u, jenis):
    """Aktifkan / nonaktifkan akun. Aturan sebenarnya dijaga Laravel; di sini hanya menyembunyikan yang pasti ditolak."""
    if u["id"] == SAYA:
        st.caption("Ini akun Anda, tidak dapat dinonaktifkan dari sini.")
        return
    kunci = f"{jenis}_{u['id']}"
    if u["aktif"]:
        yakin = st.checkbox(
            "Saya yakin: akun ini tidak bisa login lagi dan semua sesinya dihentikan", key=f"yakin_{kunci}"
        )
        if st.button("⛔ Nonaktifkan akun", disabled=not yakin, key=f"nonaktif_{kunci}"):
            jalankan(
                lambda: api.patch(f"/admin/pengguna/{u['id']}/aktif", json={"aktif": False}),
                f"Akun {u['nama']} dinonaktifkan.",
            )
    else:
        if st.button("✅ Aktifkan kembali", type="primary", key=f"aktifkan_{kunci}"):
            jalankan(
                lambda: api.patch(f"/admin/pengguna/{u['id']}/aktif", json={"aktif": True}),
                f"Akun {u['nama']} diaktifkan kembali.",
            )


def panel_staf(u):
    diri = u["id"] == SAYA
    kiri, kanan = st.columns(2)

    with kiri:
        with st.container(border=True):
            st.markdown("**Data staf**")
            with st.form(f"edit_{u['id']}"):
                nama = st.text_input("Nama", u["nama"])
                email = st.text_input("Email", u["email"])
                telepon = st.text_input("No. telepon", u["no_telepon"] or "")
                alamat = st.text_area("Alamat", u["alamat"] or "")
                peran = st.selectbox(
                    "Peran", PERAN_STAF, index=PERAN_STAF.index(u["role"]),
                    format_func=PERAN_LABEL.get, disabled=diri,
                    help="Peran akun sendiri tidak dapat diubah." if diri else None,
                )
                simpan = st.form_submit_button("💾 Simpan perubahan", type="primary")
            if simpan:
                body = {"nama": nama, "email": email, "no_telepon": telepon or None, "alamat": alamat or None}
                if not diri:
                    body["role"] = peran
                jalankan(lambda: api.put(f"/admin/pengguna/{u['id']}", json=body), "Data staf diperbarui.")

    with kanan:
        with st.container(border=True):
            st.markdown("**Akses akun**")
            st.write(f"Status: **{'Aktif' if u['aktif'] else 'Nonaktif'}** · Peran: **{PERAN_LABEL[u['role']]}**")
            if not diri:
                with st.expander("🔑 Reset password"):
                    st.caption("Membuat password baru, dan menghentikan semua sesi login pengguna ini.")
                    if st.button("Buat password baru", key=f"reset_{u['id']}"):
                        sandi = sandi_acak()
                        try:
                            api.post(f"/admin/pengguna/{u['id']}/reset-password", json={"password": sandi})
                        except api.ApiError as e:
                            tampilkan_error(e)
                        else:
                            tampilkan_sandi_baru(u["nama"], u["email"], sandi)
            blok_status(u, "staf")


def panel_pelanggan(u):
    with st.container(border=True):
        st.write(f"📞 {u['no_telepon'] or '-'}   ·   📍 {u['alamat'] or '-'}")
        st.write(f"Status: **{'Aktif' if u['aktif'] else 'Nonaktif'}** · Jumlah pesanan: **{u['pesanan_count']}**")
        blok_status(u, "pelanggan")


def form_tambah_staf():
    with st.expander("➕ Tambah staf baru"):
        with st.form("tambah_staf"):
            c1, c2 = st.columns(2)
            nama = c1.text_input("Nama *")
            email = c2.text_input("Email *")
            telepon = c1.text_input("No. telepon")
            peran = c2.selectbox("Peran *", PERAN_STAF, format_func=PERAN_LABEL.get, help="Admin punya akses penuh ke dashboard ini.")
            sandi = st.text_input("Password (kosongkan untuk dibuat otomatis)", type="password")
            kirim = st.form_submit_button("Buat akun", type="primary")

        if kirim:
            sandi_final = sandi or sandi_acak()
            try:
                api.post(
                    "/admin/pengguna",
                    json={"nama": nama, "email": email, "no_telepon": telepon or None, "role": peran, "password": sandi_final},
                )
            except api.ApiError as e:
                tampilkan_error(e)
            else:
                tampilkan_sandi_baru(nama, email, sandi_final)


def bagian(jenis):
    staf = jenis == "staf"
    if staf:
        form_tambah_staf()

    f1, f2, f3 = st.columns([3, 2, 2])
    q = f1.text_input("Cari nama / email", key=f"q_{jenis}")
    if staf:
        peran = f2.selectbox(
            "Peran", [None, "ADMIN", "KARYAWAN"], key="peran_staf",
            format_func=lambda p: "Semua" if p is None else PERAN_LABEL[p],
        )
    status = f3.selectbox("Status", ["Semua", "Aktif", "Nonaktif"], key=f"status_{jenis}")

    kunci_hal = f"hal_{jenis}"
    halaman = st.session_state.get(kunci_hal, 1)
    params = {"page": halaman, **({"staf": 1} if staf else {"role": "PELANGGAN"})}
    if q:
        params["q"] = q
    if staf and peran:
        params["role"] = peran
    if status != "Semua":
        params["aktif"] = 1 if status == "Aktif" else 0

    try:
        data = api.get("/admin/pengguna", params=params)
    except api.ApiError as e:
        tampilkan_error(e)
        return

    last = max(data["last_page"], 1)
    if halaman > last:  # filter berubah, halaman lama sudah tidak ada
        st.session_state[kunci_hal] = 1
        st.rerun()

    rows = data["data"]
    if not rows:
        st.info("Tidak ada pengguna yang cocok.")
        return

    tabel_pengguna(rows, pelanggan=not staf)
    st.caption(f"Total {data['total']} pengguna.")
    if last > 1:
        st.number_input("Halaman", min_value=1, max_value=last, key=kunci_hal)

    # Pilih lewat id (bukan nomor baris), supaya panel tidak pindah ke orang lain setelah daftar berubah
    pilihan = {u["id"]: u for u in rows}
    kunci_pilih = f"pilih_{jenis}"
    if st.session_state.get(kunci_pilih) not in pilihan:
        st.session_state.pop(kunci_pilih, None)
    id_pilih = st.selectbox(
        "Kelola pengguna", list(pilihan), key=kunci_pilih,
        format_func=lambda i: f"{pilihan[i]['nama']} · {pilihan[i]['email']}",
    )

    st.divider()
    st.subheader(pilihan[id_pilih]["nama"])
    (panel_staf if staf else panel_pelanggan)(pilihan[id_pilih])


# ================= Password baru (tampil sekali) =================
info = st.session_state.get("sandi_baru")
if info:
    with st.container(border=True):
        st.success(f"Akun **{info['nama']}** siap. Berikan data masuk ini kepada yang bersangkutan.")
        st.code(f"Email    : {info['email']}\nPassword : {info['sandi']}", language=None)
        st.caption("Password hanya ditampilkan sekali. Setelah ditutup, tidak bisa dilihat lagi (hanya bisa direset).")
        st.button("Tutup", on_click=tutup_sandi)

# ================= Tab =================
tab_staf, tab_pelanggan = st.tabs(["🧑‍💼 Staf (admin & kurir)", "🛍️ Pelanggan"])
with tab_staf:
    bagian("staf")
with tab_pelanggan:
    bagian("pelanggan")

# ================= Ganti password sendiri =================
with st.expander("🔐 Ganti password saya"):
    with st.form("ganti_sandi", clear_on_submit=True):
        lama = st.text_input("Password sekarang", type="password")
        baru = st.text_input("Password baru (minimal 8 karakter)", type="password")
        ulang = st.text_input("Ulangi password baru", type="password")
        kirim = st.form_submit_button("Ganti password", type="primary")
    if kirim:
        if baru != ulang:
            st.error("Konfirmasi password baru tidak sama.")
        else:
            jalankan(
                lambda: api.put("/profil", json={"password": baru, "password_confirmation": ulang, "password_lama": lama}),
                "Password Anda diganti.",
            )
