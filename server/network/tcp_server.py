"""The API server: TLS 1.3 over TCP with asyncio (design 3.2 TcpServer, 2.2)."""

import asyncio
import logging
import ssl
from pathlib import Path
from typing import Optional

from network.client_connection import ClientConnection
from network.dispatcher import RequestDispatcher
from protocol.errors import ApiError
from protocol.message_builder import MessageBuilder
from protocol.message_parser import MessageParser

logger = logging.getLogger(__name__)


def create_ssl_context(cert_file: Path, key_file: Path) -> ssl.SSLContext:
    """A server TLS context that accepts TLS 1.3 only, with our certificate."""
    context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    # Minimum and maximum both 1.3: a client offering only TLS 1.2 or
    # older fails the handshake before any data is sent.
    context.minimum_version = ssl.TLSVersion.TLSv1_3
    context.maximum_version = ssl.TLSVersion.TLSv1_3
    # The certificate (signed by our CA) and its private key.
    context.load_cert_chain(certfile=cert_file, keyfile=key_file)
    return context


class TcpServer:
    """Accepts clients and serves each one in its own asyncio task."""

    def __init__(
        self,
        host: str,
        port: int,
        ssl_context: ssl.SSLContext,
        dispatcher: RequestDispatcher,
    ) -> None:
        self.host = host
        self.port = port
        self.ssl_context = ssl_context
        self.dispatcher = dispatcher
        self.parser = MessageParser()
        self.builder = MessageBuilder()
        self._server: Optional[asyncio.Server] = None
        self._connections: set[ClientConnection] = set()

    async def start(self) -> None:
        """Start listening. With port 0 the OS picks a free port (tests)."""
        self._server = await asyncio.start_server(
            self.handle_client,
            self.host,
            self.port,
            ssl=self.ssl_context,
            # A client that connects but never finishes the TLS handshake
            # is dropped after 10 seconds.
            ssl_handshake_timeout=10,
        )
        self.port = self._server.sockets[0].getsockname()[1]

    async def serve_forever(self) -> None:
        await self._server.serve_forever()

    async def handle_client(
        self, reader: asyncio.StreamReader, writer: asyncio.StreamWriter
    ) -> None:
        """Runs in its own task for each client, from connect to disconnect.

        asyncio calls it after the TLS handshake succeeded.
        """
        conn = ClientConnection(reader, writer)
        self._connections.add(conn)
        logger.info("%s connected", conn.peer)
        try:
            await self._serve(conn)
        except (ConnectionError, ssl.SSLError) as error:
            logger.info("%s connection error: %s", conn.peer, type(error).__name__)
        finally:
            self._connections.discard(conn)
            await conn.close()
            logger.info("%s disconnected", conn.peer)

    async def _serve(self, conn: ClientConnection) -> None:
        """The frame loop: read a frame, parse it, dispatch it, repeat."""
        while True:
            try:
                body = await self.parser.read_frame(conn.reader)
            except ApiError as error:
                # 104: the length was too big. Answer, then close: the rest
                # of the stream can't be trusted to start at a frame.
                await conn.send_json(
                    self.builder.build_error(None, error.code, error.message)
                )
                return
            if body is None:
                return  # the client closed the connection

            try:
                request = self.parser.parse_request(body)
            except ApiError as error:
                # 101 / 102 / 105: the frame itself was whole, so the
                # connection stays open for the next request.
                await conn.send_json(
                    self.builder.build_error(error.request_id, error.code, error.message)
                )
                continue

            await self.dispatcher.dispatch(conn, request)

    async def stop(self) -> None:
        """Stop accepting clients and close the open connections."""
        if self._server is None:
            return
        self._server.close()
        for conn in list(self._connections):
            await conn.close()
        await self._server.wait_closed()
