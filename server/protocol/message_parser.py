"""Reading frames and requests from a client (design 3.2 MessageParser, 4.2)."""

import asyncio
from typing import Optional

from protocol.errors import ApiError, ErrorCode

# Frame = a 4-byte length (unsigned, big-endian) + a body of that many bytes.
LENGTH_PREFIX_SIZE = 4


class MessageParser:
    """Turns the bytes from the API connection into whole messages.

    parse_request (JSON to a request) is added in step 5.
    """

    def __init__(self, max_json_size: int = 65536) -> None:
        self.max_json_size = max_json_size

    async def read_frame(self, reader: asyncio.StreamReader) -> Optional[bytes]:
        """Read one whole frame and return its body.

        Returns None when the client has closed the connection, so the
        caller stops serving it. Raises ApiError(MESSAGE_TOO_LARGE) when the
        length is too big; the caller then closes the connection, because
        the rest of the stream can't be trusted to start at a frame.
        """
        try:
            # readexactly waits until exactly n bytes arrived, so a frame
            # split by the network into several pieces is put back together.
            header = await reader.readexactly(LENGTH_PREFIX_SIZE)
            length = int.from_bytes(header, byteorder="big", signed=False)

            # Check the size before reading the body: a client can't make
            # the server wait for, or hold in memory, a huge message.
            if length > self.max_json_size:
                raise ApiError(
                    ErrorCode.MESSAGE_TOO_LARGE,
                    f"Message is larger than {self.max_json_size} bytes",
                )

            return await reader.readexactly(length)
        except asyncio.IncompleteReadError:
            # The connection closed before the frame was complete
            # (or before a new frame started): nothing more to read.
            return None
