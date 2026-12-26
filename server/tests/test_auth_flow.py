"""The 4 auth actions end to end: a TLS client and the real routes, on tripshare_test."""

import pytest

from config import load_settings
from data.db import create_session_factory
from data.models import User
from data.session_repository import SessionRepository
from data.user_repository import UserRepository
from network.dispatcher import RequestDispatcher
from network.routes import build_routes, password_hasher
from network.tcp_server import TcpServer, create_ssl_context
from protocol.errors import ApiError, ErrorCode
from security.session_manager import SessionManager
from services.auth_service import AuthService
from tests.tls_client import call, connect, message

settings = load_settings()
DANA = {"username": "dana", "email": "dana@example.com", "password": "secret123"}


@pytest.fixture
async def server(engine):
    tcp_server = TcpServer(
        "127.0.0.1",
        0,
        create_ssl_context(settings.tls_cert, settings.tls_key),
        RequestDispatcher(build_routes(), create_session_factory(engine)),
    )
    await tcp_server.start()
    yield tcp_server
    await tcp_server.stop()


@pytest.fixture
async def client(server):
    """An open connection; call it with a request body to get the response."""
    async with connect(server) as (reader, writer):
        async def send(body: bytes) -> dict:
            return await call(reader, writer, body)
        yield send


async def test_register_login_profile_logout(client):
    registered = await client(message("REGISTER", **DANA))
    assert registered["status"] == "SUCCESS"
    user_id = registered["data"]["user_id"]

    logged_in = await client(
        message("LOGIN", email="dana@example.com", password="secret123")
    )
    token = logged_in["data"]["session_token"]
    assert len(token) == 43
    assert logged_in["data"]["user"] == {
        "user_id": user_id,
        "username": "dana",
        "display_name": "dana",
        "account_type": "public",
    }

    profile = await client(message("GET_MY_PROFILE", token=token))
    assert profile["data"]["profile"] == {
        "user_id": user_id,
        "username": "dana",
        "display_name": "dana",
        "account_type": "public",
        "bio": None,
        "profile_photo_id": None,
    }

    logged_out = await client(message("LOGOUT", token=token))
    assert logged_out["status"] == "SUCCESS"
    assert logged_out["data"] == {}

    after_logout = await client(message("GET_MY_PROFILE", token=token))
    assert after_logout["error"]["code"] == 205


async def test_database_stores_hash_and_lowercase_email(client, engine):
    await client(message("REGISTER", username="dana", email="Dana@Example.COM",
                         password="secret123"))

    async with create_session_factory(engine)() as db:
        user = await UserRepository(db).get_by_username("dana")
    assert user.email == "dana@example.com"
    assert user.password_hash.startswith("$argon2id$")
    assert "secret123" not in user.password_hash


async def test_login_email_is_case_insensitive(client):
    await client(message("REGISTER", **DANA))
    response = await client(
        message("LOGIN", email="DANA@example.com", password="secret123")
    )
    assert response["status"] == "SUCCESS"


async def test_duplicate_email_any_case_is_202(client):
    await client(message("REGISTER", **DANA))
    response = await client(message("REGISTER", username="other",
                                    email="DANA@EXAMPLE.com", password="secret123"))
    assert response["error"]["code"] == 202


async def test_duplicate_username_is_203_but_other_case_is_allowed(client):
    await client(message("REGISTER", **DANA))

    same = await client(message("REGISTER", username="dana",
                                email="other@example.com", password="secret123"))
    other_case = await client(message("REGISTER", username="Dana",
                                      email="other@example.com", password="secret123"))

    assert same["error"]["code"] == 203
    assert other_case["status"] == "SUCCESS"


async def test_wrong_password_and_unknown_email_get_the_same_201(client):
    await client(message("REGISTER", **DANA))

    wrong_password = await client(
        message("LOGIN", email="dana@example.com", password="wrong1234")
    )
    unknown_email = await client(
        message("LOGIN", email="nobody@example.com", password="secret123")
    )

    assert wrong_password["error"] == unknown_email["error"] == {
        "code": 201, "name": "INVALID_CREDENTIALS", "message": "Wrong email or password"
    }


@pytest.mark.parametrize(
    "payload",
    [
        {**DANA, "username": "ab"},
        {**DANA, "email": "not-an-email"},
        {**DANA, "password": "short1"},
    ],
    ids=["username", "email", "password"],
)
async def test_invalid_register_input_is_106(client, payload):
    response = await client(message("REGISTER", **payload))
    assert response["error"]["code"] == 106


async def test_missing_password_is_102(client):
    response = await client(message("LOGIN", email="dana@example.com"))
    assert response["error"]["code"] == 102


async def test_logout_and_profile_need_a_token(client):
    assert (await client(message("LOGOUT")))["error"]["code"] == 204
    assert (await client(message("GET_MY_PROFILE")))["error"]["code"] == 204


class NoChecksUserRepository(UserRepository):
    """Pretends no user exists, like a second sign up that ran its checks
    at the same moment as the first one."""

    async def get_by_email(self, email):
        return None

    async def get_by_username(self, username):
        return None


async def test_race_on_same_email_is_still_202(engine):
    factory = create_session_factory(engine)
    async with factory() as db:
        await UserRepository(db).create(
            User(username="dana", email="dana@example.com",
                 password_hash="x", display_name="dana")
        )
        await db.commit()

    async with factory() as db:
        service = AuthService(
            NoChecksUserRepository(db),
            SessionManager(SessionRepository(db)),
            password_hasher,
        )
        with pytest.raises(ApiError) as error:
            # The checks pass, so the UNIQUE constraint must stop it.
            await service.register("other", "dana@example.com", "secret123")

    assert error.value.code == ErrorCode.EMAIL_EXISTS
