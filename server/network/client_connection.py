"""One connected client (design 3.2 ClientConnection)."""

import asyncio
import ssl
import uuid
from typing import Optional


class ClientConnection:
    """The reader and writer of one TLS connection, and who is logged in on it."""

    def __init__(
        self, reader: asyncio.StreamReader, writer: asyncio.StreamWriter
    ) -> None:
        self.reader = reader
        self.writer = writer
        # Set by the dispatcher after a token was checked; used for logs.
        # Each request is still checked by its own token.
        self.user_id: Optional[uuid.UUID] = None
        # (ip, port) of the client, for logs.
        self.peer = writer.get_extra_info("peername")

    async def send_json(self, message: bytes) -> None:
        """Send one response frame, already built by MessageBuilder.

        drain waits while the send buffer is full, so a client that
        doesn't read can't make the server keep growing its memory.
        """
        self.writer.write(message)
        await self.writer.drain()

    async def close(self) -> None:
        """Close the connection. Safe to call more than once."""
        if self.writer.is_closing():
            return
        self.writer.close()
        try:
            await self.writer.wait_closed()
        except (ConnectionError, ssl.SSLError):
            pass  # the client was already gone
