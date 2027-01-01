"""Input rules (docs/decisions.md, "Input rules"). A broken rule raises 106."""

import re
import unicodedata
from typing import Any, Optional

from protocol.errors import ApiError, ErrorCode

# fullmatch: the whole string must match, not just a part of it.
USERNAME_PATTERN = re.compile(r"[A-Za-z0-9_.]{3,30}")
EMAIL_MAX_LENGTH = 255
PASSWORD_MIN_LENGTH = 8
PASSWORD_MAX_LENGTH = 128
DISPLAY_NAME_MAX_LENGTH = 50  # users.display_name is VARCHAR(50)
BIO_MAX_LENGTH = 300  # users.bio is VARCHAR(300)
ACCOUNT_TYPES = ("public", "private")


def wrong_type(field: str) -> ApiError:
    """102: the field was sent, but not as the JSON type it must be."""
    return ApiError(ErrorCode.INVALID_STRUCTURE, f"Invalid field: payload.{field}")


def require_str(payload: dict[str, Any], field: str) -> str:
    """Return payload[field] if it is a string; otherwise 102 (wrong structure)."""
    value = payload.get(field)
    if not isinstance(value, str):
        raise wrong_type(field)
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


def clean_display_name(value: Any) -> str:
    """The name shown on the profile: 1-50 characters after trimming the
    spaces around it, with no line breaks or other control characters.
    Returns the trimmed name."""
    if not isinstance(value, str):
        raise wrong_type("display_name")
    name = value.strip()
    # Category "Cc" = control characters: newline, tab, and the invisible ones.
    has_control = any(unicodedata.category(char) == "Cc" for char in name)
    if not 1 <= len(name) <= DISPLAY_NAME_MAX_LENGTH or has_control:
        raise ApiError(
            ErrorCode.VALIDATION_ERROR,
            "display_name: 1-50 characters, on one line",
        )
    return name


def clean_bio(value: Any) -> Optional[str]:
    """Up to 300 characters after trimming (line breaks are fine).
    null, "" or only spaces clear the bio: returns None."""
    if value is None:
        return None
    if not isinstance(value, str):
        raise wrong_type("bio")
    bio = value.strip()
    if bio == "":
        return None
    if len(bio) > BIO_MAX_LENGTH:
        raise ApiError(ErrorCode.VALIDATION_ERROR, "bio: up to 300 characters")
    return bio


def validate_account_type(value: Any) -> str:
    """Exactly "public" or "private" (lowercase, as stored)."""
    if not isinstance(value, str):
        raise wrong_type("account_type")
    if value not in ACCOUNT_TYPES:
        raise ApiError(
            ErrorCode.VALIDATION_ERROR, "account_type: public or private"
        )
    return value
