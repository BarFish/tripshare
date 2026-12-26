"""Tests for the input rules (docs/decisions.md)."""

import pytest

from protocol.errors import ApiError, ErrorCode
from services.validation import (
    require_str,
    validate_email,
    validate_password,
    validate_username,
)


@pytest.mark.parametrize("username", ["bar", "Bar_Fish.1", "a" * 30])
def test_good_usernames(username):
    validate_username(username)  # no error


@pytest.mark.parametrize(
    "username",
    ["ab", "a" * 31, "bar fish", "bar-fish", "בר", "bar\n", ""],
    ids=["2-chars", "31-chars", "space", "dash", "hebrew", "newline", "empty"],
)
def test_bad_usernames_are_106(username):
    with pytest.raises(ApiError) as error:
        validate_username(username)
    assert error.value.code == ErrorCode.VALIDATION_ERROR


@pytest.mark.parametrize("email", ["bar@example.com", "Bar.F+1@mail.co.il"])
def test_good_emails(email):
    validate_email(email)


@pytest.mark.parametrize(
    "email",
    [
        "barexample.com",
        "bar@@example.com",
        "bar@ex@ample.com",
        "@example.com",
        "bar@example",
        "bar@.com",
        "bar@example.",
        "bar @example.com",
        "b" * 250 + "@x.com",
    ],
    ids=["no-at", "two-at", "at-in-domain", "no-local", "no-dot", "dot-start",
         "dot-end", "space", "too-long"],
)
def test_bad_emails_are_106(email):
    with pytest.raises(ApiError) as error:
        validate_email(email)
    assert error.value.code == ErrorCode.VALIDATION_ERROR


@pytest.mark.parametrize("password", ["secret12", "a1" * 64])
def test_good_passwords(password):
    validate_password(password)


@pytest.mark.parametrize(
    "password",
    ["secre12", "a1" * 64 + "x", "secretpass", "12345678"],
    ids=["7-chars", "129-chars", "no-digit", "no-letter"],
)
def test_bad_passwords_are_106(password):
    with pytest.raises(ApiError) as error:
        validate_password(password)
    assert error.value.code == ErrorCode.VALIDATION_ERROR


@pytest.mark.parametrize("payload", [{}, {"email": 5}, {"email": None}])
def test_missing_or_non_text_field_is_102(payload):
    with pytest.raises(ApiError) as error:
        require_str(payload, "email")
    assert error.value.code == ErrorCode.INVALID_STRUCTURE
