"""Tests for MessageParser.read_frame (design 4.2)."""

import asyncio
import json

import pytest

from protocol.errors import ApiError, ErrorCode
from protocol.message_parser import MessageParser


def frame(body: bytes) -> bytes:
    """Build a frame the way a client sends it: 4-byte big-endian length + body."""
    return len(body).to_bytes(4, "big") + body


async def test_reads_one_whole_frame():
    reader = asyncio.StreamReader()
    reader.feed_data(frame(b'{"a": 1}'))

    assert await MessageParser().read_frame(reader) == b'{"a": 1}'


async def test_frame_split_into_three_pieces_is_put_together():
    reader = asyncio.StreamReader()
    data = frame(b'{"action": "LOGIN"}')
    # Start reading before any byte has arrived.
    task = asyncio.create_task(MessageParser().read_frame(reader))

    # The network delivers the frame in 3 pieces; the first one cuts the
    # length prefix itself in half.
    for piece in (data[:2], data[2:9], data[9:]):
        reader.feed_data(piece)
        await asyncio.sleep(0)  # let read_frame run with what arrived so far

    assert await task == b'{"action": "LOGIN"}'


async def test_two_frames_in_one_piece_are_read_separately():
    reader = asyncio.StreamReader()
    reader.feed_data(frame(b'{"n": 1}') + frame(b'{"n": 2}'))
    parser = MessageParser()

    assert await parser.read_frame(reader) == b'{"n": 1}'
    assert await parser.read_frame(reader) == b'{"n": 2}'


async def test_frame_of_exactly_max_size_is_accepted():
    reader = asyncio.StreamReader()
    reader.feed_data(frame(b"x" * 65536))

    assert len(await MessageParser().read_frame(reader)) == 65536


async def test_too_large_length_raises_104_before_reading_body():
    reader = asyncio.StreamReader()
    # Only the length prefix (65,537) is sent, no body. If read_frame tried
    # to read the body it would wait forever; wait_for would then fail
    # with TimeoutError instead of ApiError.
    reader.feed_data((65537).to_bytes(4, "big"))

    with pytest.raises(ApiError) as error:
        await asyncio.wait_for(MessageParser().read_frame(reader), timeout=1)

    assert error.value.code == ErrorCode.MESSAGE_TOO_LARGE


async def test_closed_connection_returns_none():
    reader = asyncio.StreamReader()
    reader.feed_eof()

    assert await MessageParser().read_frame(reader) is None


async def test_connection_closed_mid_frame_returns_none():
    reader = asyncio.StreamReader()
    reader.feed_data(frame(b'{"a": 1}')[:6])  # length + 2 of 8 body bytes
    reader.feed_eof()

    assert await MessageParser().read_frame(reader) is None


def test_error_codes_match_design():
    # A few spot checks against the table in design 4.7.
    assert ErrorCode.INVALID_JSON == 101
    assert ErrorCode.MESSAGE_TOO_LARGE == 104
    assert ErrorCode.INVALID_CREDENTIALS == 201
    assert ErrorCode.SESSION_EXPIRED == 206
    assert ErrorCode.IMAGE_SERVER_BUSY == 710
    assert len(ErrorCode) == 38


# ---- parse_request (design 4.3) ----

REQUEST_ID = "d83b2f61-7a0c-4e95-91d4-3c5e8b0a2f17"


def body(**overrides) -> bytes:
    """A valid LOGIN request body; overrides change or add fields."""
    message = {
        "version": 1,
        "request_id": REQUEST_ID,
        "action": "LOGIN",
        "payload": {"email": "dana@example.com", "password": "secret123"},
    }
    message.update(overrides)
    return json.dumps(message).encode("utf-8")


def parse_error(raw: bytes) -> ApiError:
    with pytest.raises(ApiError) as error:
        MessageParser().parse_request(raw)
    return error.value


def test_valid_request_is_parsed():
    request = MessageParser().parse_request(body(session_token="abc"))

    assert request.action == "LOGIN"
    assert request.request_id == REQUEST_ID
    assert request.session_token == "abc"
    assert request.payload["email"] == "dana@example.com"


def test_session_token_is_optional():
    assert MessageParser().parse_request(body()).session_token is None


@pytest.mark.parametrize(
    "raw",
    [b"", b"[1, 2]", b' {"version": 1}', b"{not json", b'{"a": "\xff"}'],
    ids=["empty", "array", "space-first", "broken", "not-utf8"],
)
def test_not_json_object_is_101(raw):
    error = parse_error(raw)
    assert error.code == ErrorCode.INVALID_JSON
    assert error.request_id is None  # message couldn't be read


def test_other_version_is_105():
    error = parse_error(body(version=2))
    assert error.code == ErrorCode.UNSUPPORTED_VERSION
    assert error.request_id == REQUEST_ID


@pytest.mark.parametrize("field", ["version", "request_id", "action", "payload"])
def test_missing_field_is_102(field):
    message = json.loads(body())
    del message[field]

    error = parse_error(json.dumps(message).encode())
    assert error.code == ErrorCode.INVALID_STRUCTURE
    assert field in error.message


@pytest.mark.parametrize(
    "overrides",
    [
        {"version": "1"},  # string, not int: strict mode
        {"version": True},
        {"action": 5},
        {"payload": "text"},
        {"session_token": 123},
        {"request_id": "not-a-uuid"},
        {"extra_field": 1},
    ],
    ids=["version-str", "version-bool", "action-int", "payload-str",
         "token-int", "request-id-not-uuid", "unknown-field"],
)
def test_wrong_type_or_unknown_field_is_102(overrides):
    assert parse_error(body(**overrides)).code == ErrorCode.INVALID_STRUCTURE


def test_error_message_never_contains_field_values():
    # A wrong-type payload field must not echo the password back.
    error = parse_error(body(payload="secret123"))
    assert "secret123" not in error.message
