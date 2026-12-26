"""Tests for PasswordHasher (Argon2id)."""

from security.password_hasher import PasswordHasher

hasher = PasswordHasher()


def test_hash_is_argon2id_and_not_the_password():
    password_hash = hasher.hash("secret123")

    assert password_hash.startswith("$argon2id$")
    assert "secret123" not in password_hash


def test_same_password_gives_different_hashes():
    # A random salt per hash: equal passwords can't be spotted in the database.
    assert hasher.hash("secret123") != hasher.hash("secret123")


def test_verify_right_and_wrong_password():
    password_hash = hasher.hash("secret123")

    assert hasher.verify(password_hash, "secret123") is True
    assert hasher.verify(password_hash, "secret124") is False


def test_verify_with_broken_hash_returns_false():
    assert hasher.verify("not-a-hash", "secret123") is False
