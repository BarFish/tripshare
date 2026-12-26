"""Error codes of the protocol (design 4.7) and the exception that carries them."""

from enum import IntEnum, unique
from typing import Optional


# @unique: Python raises an error at import if two names share a number,
# so a typo can't silently make two errors the same code.
@unique
class ErrorCode(IntEnum):
    # 1xx: protocol
    INVALID_JSON = 101  # not valid JSON, or doesn't start with '{'
    INVALID_STRUCTURE = 102  # required field missing or of the wrong type
    UNKNOWN_ACTION = 103
    MESSAGE_TOO_LARGE = 104  # Length bigger than allowed; connection is closed
    UNSUPPORTED_VERSION = 105
    VALIDATION_ERROR = 106  # a field breaks a rule (length, format)
    INTERNAL_ERROR = 107  # unexpected server error
    RATE_LIMITED = 108
    REQUEST_ID_CONFLICT = 109

    # 2xx: authentication and sessions
    INVALID_CREDENTIALS = 201  # wrong email or password (same for both)
    EMAIL_EXISTS = 202
    USERNAME_EXISTS = 203
    SESSION_REQUIRED = 204  # no session_token sent
    SESSION_INVALID = 205  # unknown or revoked token
    SESSION_EXPIRED = 206
    TOO_MANY_ATTEMPTS = 207

    # 3xx: permissions
    FORBIDDEN = 301

    # 4xx: not found
    USER_NOT_FOUND = 401
    TRIP_NOT_FOUND = 402
    DESTINATION_NOT_FOUND = 403
    ACTIVITY_NOT_FOUND = 404
    CITY_NOT_FOUND = 405
    PHOTO_NOT_FOUND = 406

    # 5xx: follows
    CANNOT_FOLLOW_SELF = 501
    ALREADY_FOLLOWING = 502
    FOLLOW_REQUEST_NOT_FOUND = 503

    # 6xx: trip content
    INVALID_DATES = 601
    INVALID_ORDER_LIST = 602

    # 7xx: images
    IMAGE_TOO_LARGE = 701
    UNSUPPORTED_IMAGE_TYPE = 702
    INVALID_IMAGE = 703
    TRANSFER_NOT_FOUND = 704
    CHUNK_OUT_OF_ORDER = 705
    SIZE_MISMATCH = 706
    INVALID_TICKET = 707
    TICKET_EXPIRED = 708
    TOO_MANY_TRANSFERS = 709
    IMAGE_SERVER_BUSY = 710


class ApiError(Exception):
    """An error that is sent to the client as an ERROR response.

    Code that finds a problem raises ApiError; the dispatcher (step 6) catches
    it and sends {"code", "name", "message"}. The message is shown to the
    client, so it must never contain internal details or secrets.

    request_id is set only by parse_request, when the request was not
    accepted but its request_id could still be read, so the client can
    match the error to its request.
    """

    def __init__(
        self, code: ErrorCode, message: str, request_id: Optional[str] = None
    ) -> None:
        super().__init__(message)
        self.code = code
        self.message = message
        self.request_id = request_id
