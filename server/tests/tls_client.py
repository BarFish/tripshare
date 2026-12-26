"""A small TLS test client, used by the integration tests.

It behaves like the app: trusts only our CA and checks the name localhost.
"""

import asyncio
import contextlib
import json
import ssl
import uuid

from config import load_settings

CA_FILE = load_settings().tls_cert.parent / "ca.crt"


def client_context() -> ssl.SSLContext:
    return ssl.create_default_context(cafile=CA_FILE)


@contextlib.asynccontextmanager
async def connect(server, context=None):
    reader, writer = await asyncio.open_connection(
        "127.0.0.1", server.port,
        ssl=context or client_context(), server_hostname="localhost",
    )
    try:
        yield reader, writer
    finally:
        writer.close()
        with contextlib.suppress(ConnectionError, ssl.SSLError):
            await writer.wait_closed()


async def send(writer, body: bytes) -> None:
    writer.write(len(body).to_bytes(4, "big") + body)
    await writer.drain()


async def receive(reader) -> dict:
    length = int.from_bytes(await reader.readexactly(4), "big")
    return json.loads(await reader.readexactly(length))


def message(action: str, token=None, **payload) -> bytes:
    request = {
        "version": 1,
        "request_id": str(uuid.uuid4()),
        "action": action,
        "payload": payload,
    }
    if token is not None:
        request["session_token"] = token
    return json.dumps(request).encode()


async def call(reader, writer, body: bytes) -> dict:
    await send(writer, body)
    return await receive(reader)
