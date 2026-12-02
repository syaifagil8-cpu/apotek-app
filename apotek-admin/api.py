import requests
import streamlit as st

BASE_URL = "http://127.0.0.1:8000/api"


class ApiError(Exception):
    """Error dari server Laravel (atau gagal terhubung)."""

    def __init__(self, status, message, errors=None):
        super().__init__(message)
        self.status = status
        self.message = message
        self.errors = errors or {}


def _headers():
    headers = {"Accept": "application/json"}
    token = st.session_state.get("token")
    if token:
        headers["Authorization"] = f"Bearer {token}"
    return headers


def request(method, path, **kwargs):
    try:
        r = requests.request(
            method, f"{BASE_URL}{path}", headers=_headers(), timeout=15, **kwargs
        )
    except requests.exceptions.ConnectionError:
        raise ApiError(0, "Tidak bisa terhubung ke server. Pastikan `php artisan serve` berjalan.")

    try:
        data = r.json()
    except ValueError:
        data = {}

    if not r.ok:
        raise ApiError(r.status_code, data.get("message", f"Error {r.status_code}"), data.get("errors"))
    return data


def get(path, params=None):
    return request("GET", path, params=params)


def post(path, json=None):
    return request("POST", path, json=json)


def put(path, json=None):
    return request("PUT", path, json=json)


def patch(path, json=None):
    return request("PATCH", path, json=json)


def delete(path):
    return request("DELETE", path)


def login(email, password):
    return post("/login", json={"email": email, "password": password})