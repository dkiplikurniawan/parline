"""Language negotiation and localised error messages (EN default, ID)."""

from __future__ import annotations

SUPPORTED = ("en", "id")

ERROR_MESSAGES: dict[str, dict[str, str]] = {
    "en": {
        "INVALID_CREDENTIALS": "Username or password is incorrect.",
        "UNAUTHORIZED": "Sign in again: the session is missing, invalid or expired.",
        "FORBIDDEN_ROLE": "Your role cannot perform this action.",
        "BRANCH_ACCESS_DENIED": "You are not assigned to this branch.",
        "NOT_FOUND": "The requested item was not found.",
        "PO_NOT_DRAFT": "This purchase order has already been decided.",
        "DRAFT_ALREADY_EXISTS": "This branch already has an open draft purchase order.",
        "VALIDATION_ERROR": "Some fields are missing or invalid.",
        "OVERRIDE_REASON_REQUIRED": "Add a reason (3-500 characters) before modifying or "
        "rejecting this purchase order.",
        "MODIFY_WITHOUT_CHANGES": "No quantity was changed. Use approve instead.",
        "NOTHING_TO_ORDER": "No item needs ordering right now, so no draft was created.",
        "BATCH_TOO_LARGE": "Send at most 100 stock counts per batch.",
        "FORECASTS_UNAVAILABLE": "Forecasts are not available yet. Run forecasting.py.",
        "SERVICE_UNAVAILABLE": "The database is busy or unavailable. Try again shortly.",
        "INTERNAL_ERROR": "Something went wrong on the server. Quote the request ID if you "
        "report it.",
        "ABOVE_SHELF_LIFE_CAP": "Approved quantity exceeds expected sell-through before expiry.",
    },
    "id": {
        "INVALID_CREDENTIALS": "Nama pengguna atau kata sandi salah.",
        "UNAUTHORIZED": "Silakan masuk lagi: sesi tidak ada, tidak valid, atau kedaluwarsa.",
        "FORBIDDEN_ROLE": "Peran Anda tidak dapat melakukan tindakan ini.",
        "BRANCH_ACCESS_DENIED": "Anda tidak ditugaskan di cabang ini.",
        "NOT_FOUND": "Data yang diminta tidak ditemukan.",
        "PO_NOT_DRAFT": "Purchase order ini sudah diputuskan.",
        "DRAFT_ALREADY_EXISTS": "Cabang ini sudah memiliki draf purchase order yang terbuka.",
        "VALIDATION_ERROR": "Ada kolom yang kosong atau tidak valid.",
        "OVERRIDE_REASON_REQUIRED": "Tambahkan alasan (3-500 karakter) sebelum mengubah atau "
        "menolak purchase order ini.",
        "MODIFY_WITHOUT_CHANGES": "Tidak ada jumlah yang diubah. Gunakan setujui.",
        "NOTHING_TO_ORDER": "Tidak ada barang yang perlu dipesan saat ini, jadi draf tidak dibuat.",
        "BATCH_TOO_LARGE": "Kirim maksimal 100 hitungan stok per batch.",
        "FORECASTS_UNAVAILABLE": "Prediksi belum tersedia. Jalankan forecasting.py.",
        "SERVICE_UNAVAILABLE": "Database sedang sibuk atau tidak tersedia. Coba lagi sebentar.",
        "INTERNAL_ERROR": "Terjadi kesalahan di server. Sebutkan request ID saat melapor.",
        "ABOVE_SHELF_LIFE_CAP": "Jumlah yang disetujui melebihi perkiraan penjualan sebelum "
        "kedaluwarsa.",
    },
}


def negotiate(accept_language: str | None) -> str:
    """Pick ``id`` or ``en`` from an Accept-Language header (q-values respected)."""
    if not accept_language:
        return "en"
    ranked: list[tuple[float, int, str]] = []
    for position, part in enumerate(accept_language.split(",")):
        pieces = part.strip().split(";")
        tag = pieces[0].strip().lower()
        quality = 1.0
        for parameter in pieces[1:]:
            name, _, value = parameter.strip().partition("=")
            if name == "q":
                try:
                    quality = float(value)
                except ValueError:
                    quality = 0.0
        primary = tag.split("-")[0]
        if primary in SUPPORTED and quality > 0:
            ranked.append((-quality, position, primary))
    return sorted(ranked)[0][2] if ranked else "en"


def message(code: str, language: str) -> str:
    return ERROR_MESSAGES.get(language, ERROR_MESSAGES["en"]).get(
        code, ERROR_MESSAGES["en"].get(code, code)
    )
