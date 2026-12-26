"""Tests for MessageParser.read_frame (design 4.2)."""

import asyncio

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
