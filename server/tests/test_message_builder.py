"""Tests for MessageBuilder (design 4.3)."""

import json

from protocol.errors import ErrorCode
from protocol.message_builder import MessageBuilder

REQUEST_ID = "d83b2f61-7a0c-4e95-91d4-3c5e8b0a2f17"


def unframe(frame: bytes) -> dict:
    """Check the length prefix and return the JSON body."""
    length = int.from_bytes(frame[:4], "big")
    assert length == len(frame) - 4
    return json.loads(frame[4:].decode("utf-8"))


def test_build_ok():
    message = unframe(MessageBuilder().build_ok(REQUEST_ID, {"user_id": "u1"}))

    assert message == {
        "version": 1,
        "request_id": REQUEST_ID,
        "status": "SUCCESS",
        "data": {"user_id": "u1"},
    }


def test_build_error():
    frame = MessageBuilder().build_error(
        REQUEST_ID, ErrorCode.INVALID_CREDENTIALS, "Wrong email or password"
    )

    assert unframe(frame) == {
        "version": 1,
        "request_id": REQUEST_ID,
        "status": "ERROR",
        "error": {
            "code": 201,
            "name": "INVALID_CREDENTIALS",
            "message": "Wrong email or password",
        },
    }


def test_build_error_without_request_id_sends_null():
    frame = MessageBuilder().build_error(None, ErrorCode.INVALID_JSON, "Bad JSON")

    assert unframe(frame)["request_id"] is None


def test_non_ascii_text_is_utf8_and_length_counts_bytes():
    # "שלום" is 4 characters but 8 bytes in UTF-8; the prefix counts bytes.
    message = unframe(MessageBuilder().build_ok(REQUEST_ID, {"name": "שלום"}))

    assert message["data"]["name"] == "שלום"
