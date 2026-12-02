import streamlit as st

import api
from util import terapkan_gaya

st.set_page_config(page_title="Admin Apotek", page_icon="💊", layout="wide")
terapkan_gaya()


def halaman_login():
    st.title("💊 Admin Apotek")
    st.caption("Masuk dengan akun admin")

    with st.form("form_login"):
        email = st.text_input("Email")
        password = st.text_input("Password", type="password")
        kirim = st.form_submit_button("Masuk", type="primary")

    if kirim:
        try:
            data = api.login(email, password)
        except api.ApiError as e:
            st.error(e.message)
            return

        if data["user"]["role"] != "ADMIN":
            st.error("Akun ini bukan admin.")
            return

        st.session_state["token"] = data["token"]
        st.session_state["user"] = data["user"]
        st.rerun()


def keluar():
    try:
        api.post("/logout")
    except api.ApiError:
        pass
    st.session_state.clear()
    st.rerun()


# Login dianggap sah hanya jika token DAN data user sama-sama ada
sudah_login = "token" in st.session_state and "user" in st.session_state

if not sudah_login:
    # Buang sisa login yang setengah jalan (mis. token ada tapi user hilang)
    st.session_state.pop("token", None)
    st.session_state.pop("user", None)
    halaman_login()
else:
    menu = st.navigation(
        [
            st.Page("halaman/dashboard.py", title="Dashboard", icon="📊", default=True),
            st.Page("halaman/kasir.py", title="Kasir", icon="🛒"),
            st.Page("halaman/pengguna.py", title="Pengguna", icon="👥"),
            st.Page("halaman/pesanan.py", title="Pesanan", icon="🧾"),
            st.Page("halaman/produk.py", title="Produk & Stok", icon="💊"),
            st.Page("halaman/laporan.py", title="Laporan", icon="📈"),
        ]
    )
    with st.sidebar:
        st.write(f"👤 {st.session_state['user']['nama']}")
        if st.button("Keluar"):
            keluar()
    menu.run()