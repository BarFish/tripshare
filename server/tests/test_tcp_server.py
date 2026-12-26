"""Integration tests: a real TLS client talks to a real TcpServer.

The server uses tripshare_test and small test handlers; the real auth
handlers come in step 8.
"""

import asyncio
import contextlib
import json
import ssl
import uuid

import pytest

from config import load_settings
from data.db import create_session_factory
from data.models import User
from data.session_repository import SessionRepository
from data.user_repository import UserRepository
from network.dispatcher import RequestContext, RequestDispatcher
from network.tcp_server import TcpServer, create_ssl_context
from protocol.errors import ApiError, ErrorCode
from security.session_manager import SessionManager

settings = load_settings()
CA_FILE = settings.tls_cert.parent / "ca.crt"


# ---- test handlers ----

async def login_handler(ctx: RequestContext) -> dict:
    return {"hello": ctx.request.payload.get("name")}


async def whoami_handler(ctx: RequestContext) -> dict:
    return {"user_id": str(ctx.user_id)}


async def crash_handler(ctx: RequestContext) -> dict:
    # Saves a user, then fails: the user must not stay in the database.
    await UserRepository(ctx.db).create(
        User(username="ghost", email="ghost@example.com",
             password_hash="x", display_name="ghost")
    )
    raise RuntimeError("bug")


async def api_error_handler(ctx: RequestContext) -> dict:
    raise ApiError(ErrorCode.EMAIL_EXISTS, "Email is already registered")


ROUTES = {
    "LOGIN": login_handler,  # public
    "WHOAMI": whoami_handler,  # needs a token
    "CRASH": crash_handler,
    "API_ERROR": api_error_handler,
}


# ---- fixtures and helpers ----

@pytest.fixture
async def server(engine):
    session_factory = create_session_factory(engine)
    tcp_server = TcpServer(
        "127.0.0.1",
        0,  # any free port
        create_ssl_context(settings.tls_cert, settings.tls_key),
        RequestDispatcher(dict(ROUTES), session_factory),
    )
    await tcp_server.start()
    yield tcp_server
    await tcp_server.stop()


def client_context() -> ssl.SSLContext:
    """Like the app: trusts only our CA and checks the server name."""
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


# ---- tests ----

async def test_public_action_succeeds_and_echoes_request_id(server):
    body = message("LOGIN", name="dana")
    async with connect(server) as (reader, writer):
        response = await call(reader, writer, body)

    assert response["status"] == "SUCCESS"
    assert response["data"] == {"hello": "dana"}
    assert response["request_id"] == json.loads(body)["request_id"]


async def test_unknown_action_is_103(server):
    async with connect(server) as (reader, writer):
        response = await call(reader, writer, message("NO_SUCH_ACTION"))

    assert response["error"]["code"] == 103


async def test_protected_action_without_token_is_204(server):
    async with connect(server) as (reader, writer):
        response = await call(reader, writer, message("WHOAMI"))

    assert response["error"]["code"] == 204


async def test_protected_action_with_unknown_token_is_205(server):
    async with connect(server) as (reader, writer):
        response = await call(reader, writer, message("WHOAMI", token="fake"))

    assert response["error"]["code"] == 205


async def test_protected_action_with_valid_token_gets_user(server, engine):
    # Create a user and a session directly in the database.
    async with create_session_factory(engine)() as db:
        user = await UserRepository(db).create(
            User(username="dana", email="dana@example.com",
                 password_hash="x", display_name="dana")
        )
        token = await SessionManager(SessionRepository(db)).create_session(user.user_id)
        await db.commit()

    async with connect(server) as (reader, writer):
        response = await call(reader, writer, message("WHOAMI", token=token))

    assert response["data"] == {"user_id": str(user.user_id)}


async def test_bad_json_is_101_and_connection_stays_open(server):
    async with connect(server) as (reader, writer):
        bad = await call(reader, writer, b"{not json")
        good = await call(reader, writer, message("LOGIN", name="dana"))

    assert bad["error"]["code"] == 101
    assert bad["request_id"] is None
    assert good["status"] == "SUCCESS"



async def test_crash_is_107_and_database_is_rolled_back(server, engine):
    async with create_session_factory(engine)() as db:
        user = await UserRepository(db).create(
            User(username="dana", email="dana@example.com",
                 password_hash="x", display_name="dana")
        )
        token = await SessionManager(SessionRepository(db)).create_session(user.user_id)
        await db.commit()

    async with connect(server) as (reader, writer):
        crash = await call(reader, writer, message("CRASH", token=token))
        api_error = await call(reader, writer, message("API_ERROR", token=token))

    assert crash["error"] == {
        "code": 107, "name": "INTERNAL_ERROR", "message": "Internal server error"
    }  # no details of the bug leak to the client
    assert api_error["error"]["code"] == 202

    async with create_session_factory(engine)() as db:
        assert await UserRepository(db).get_by_username("ghost") is None


async def test_too_large_frame_is_104_and_connection_closed(server):
    async with connect(server) as (reader, writer):
        writer.write((65537).to_bytes(4, "big"))
        await writer.drain()
        response = await receive(reader)
        with contextlib.suppress(ConnectionError, ssl.SSLError):
            rest = await reader.read()

    assert response["error"]["code"] == 104
    assert rest == b""  # the server closed the connection


async def test_tls_12_client_is_refused(server):
    context = client_context()
    context.maximum_version = ssl.TLSVersion.TLSv1_2

    # The server answers with a TLS alert and closes the connection. Python
    # reports it as SSLError, or on Windows sometimes as ConnectionResetError.
    with pytest.raises((ssl.SSLError, ConnectionResetError)):
        async with connect(server, context):
            pass


async def test_client_that_does_not_trust_our_ca_is_refused(server):
    # A normal client with the system's CAs only: our certificate is not
    # trusted, so the client stops the handshake (no man-in-the-middle).
    with pytest.raises(ssl.SSLCertVerificationError):
        async with connect(server, ssl.create_default_context()):
            pass
