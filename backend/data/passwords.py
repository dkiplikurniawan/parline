"""Password hashing with the standard library's scrypt (no passlib/bcrypt dependency).

Encoded format: ``scrypt$<n>$<r>$<p>$<salt_b64>$<hash_b64>``. The parameters travel
with the hash, so they can be raised later without invalidating stored passwords.
"""

from __future__ import annotations

import base64
import hashlib
import hmac
import os

SCRYPT_N = 2**14
SCRYPT_R = 8
SCRYPT_P = 1
DERIVED_KEY_BYTES = 32
SALT_BYTES = 16
_PREFIX = "scrypt"


def _derive(password: str, salt: bytes, n: int, r: int, p: int, dklen: int) -> bytes:
    return hashlib.scrypt(password.encode("utf-8"), salt=salt, n=n, r=r, p=p, dklen=dklen)


def hash_password(password: str, *, salt: bytes | None = None) -> str:
    """Hash ``password`` with a fresh random salt (or the given one, for tests)."""
    if not password:
        raise ValueError("password must not be empty")
    salt = salt if salt is not None else os.urandom(SALT_BYTES)
    digest = _derive(password, salt, SCRYPT_N, SCRYPT_R, SCRYPT_P, DERIVED_KEY_BYTES)
    salt_b64 = base64.b64encode(salt).decode("ascii")
    hash_b64 = base64.b64encode(digest).decode("ascii")
    return f"{_PREFIX}${SCRYPT_N}${SCRYPT_R}${SCRYPT_P}${salt_b64}${hash_b64}"


def verify_password(password: str, encoded: str) -> bool:
    """Check ``password`` against an encoded hash in constant time.

    Returns False for a wrong password. Raises ValueError for a malformed stored hash,
    because that is a data bug that must surface, not a failed login.
    """
    parts = encoded.split("$")
    if len(parts) != 6 or parts[0] != _PREFIX:
        raise ValueError("stored password hash is not in scrypt$n$r$p$salt$hash format")
    try:
        n, r, p = (int(value) for value in parts[1:4])
        salt = base64.b64decode(parts[4], validate=True)
        expected = base64.b64decode(parts[5], validate=True)
    except ValueError as exc:
        raise ValueError(f"stored password hash is corrupt: {exc}") from exc
    candidate = _derive(password, salt, n, r, p, len(expected))
    return hmac.compare_digest(candidate, expected)
