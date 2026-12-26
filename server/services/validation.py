"""Input rules (docs/decisions.md, "Input rules"). A broken rule raises 106."""

import re
from typing import Any

from protocol.errors import ApiError, ErrorCode

# fullmatch: the whole string must match, not just a part of it.
USERNAME_PATTERN = re.compile(r"[A-Za-z0-9_.]{3,30}")
EMAIL_MAX_LENGTH = 255
PASSWORD_MIN_LENGTH = 8
PASSWORD_MAX_LENGTH = 128


def require_str(payload: dict[str, Any], field: str) -> str:
    """Return payload[field] if it is a string; otherwise 102 (wrong structure)."""
    value = payload.get(field)
    if not isinstance(value, str):
        raise ApiError(ErrorCode.INVALID_STRUCTURE, f"Invalid field: payload.{field}")
    return value


def validate_username(username: str) -> None:
    """3-30 characters: English letters, digits, '_' and '.'."""
    if not USERNAME_PATTERN.fullmatch(username):
        raise ApiError(
            ErrorCode.VALIDATION_ERROR,
            "username: 3-30 characters, only letters, digits, _ and .",
        )


def validate_email(email: str) -> None:
    """A simple format check: up to 255 characters, no spaces,
    one '@', text before it, and a dot inside the domain.

    It doesn't prove the address exists; the verification code will.
    """
    local, at, domain = email.partition("@")
    valid = (
        len(email) <= EMAIL_MAX_LENGTH
        and not any(char.isspace() for char in email)
        and email.count("@") == 1
        and local != ""
        and "." in domain.strip(".")  # a dot, not only at the start or end
    )
    if not valid:
        raise ApiError(ErrorCode.VALIDATION_ERROR, "email: not a valid address")


def validate_password(password: str) -> None:
    """8-128 characters, with at least one letter and one digit."""
    valid = (
        PASSWORD_MIN_LENGTH <= len(password) <= PASSWORD_MAX_LENGTH
        and any(char.isalpha() for char in password)
        and any(char.isdigit() for char in password)
    )
    if not valid:
        raise ApiError(
            ErrorCode.VALIDATION_ERROR,
            "password: 8-128 characters, with a letter and a digit",
        )
