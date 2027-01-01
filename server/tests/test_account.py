"""CHANGE_PASSWORD and DELETE_ACCOUNT end to end, on tripshare_test."""

import pytest
from sqlalchemy import func, select

from data.db import create_session_factory
from data.models import UserSession
from data.user_repository import UserRepository
from tests.tls_client import message

EMAIL = "dana@example.com"
OLD = "secret123"
NEW = "newpass456"


async def log_in(client, email=EMAIL, password=OLD) -> dict:
    return await client(message("LOGIN", email=email, password=password))


async def sign_up(client, username="dana", email=EMAIL) -> str:
    """Register and log in; return the session token."""
    await client(message("REGISTER", username=username, email=email, password=OLD))
    return (await log_in(client, email))["data"]["session_token"]


@pytest.fixture
async def token(client) -> str:
    return await sign_up(client)


async def works(client, token) -> bool:
    """True if the token is still a valid session."""
    response = await client(message("GET_MY_PROFILE", token=token))
    return response["status"] == "SUCCESS"


async def change(client, token, old=OLD, new=NEW) -> dict:
    return await client(
        message("CHANGE_PASSWORD", token=token, old_password=old, new_password=new)
    )


async def delete(client, token, password=OLD) -> dict:
    return await client(message("DELETE_ACCOUNT", token=token, password=password))


def error_code(response) -> int:
    return response["error"]["code"]


# ---------- CHANGE_PASSWORD ----------


async def test_change_password(client, token):
    response = await change(client, token)
    assert response["status"] == "SUCCESS"
    assert response["data"] == {}

    assert error_code(await log_in(client, password=OLD)) == 201
    assert (await log_in(client, password=NEW))["status"] == "SUCCESS"


async def test_new_password_is_stored_as_a_hash(client, token, engine):
    await change(client, token)

    async with create_session_factory(engine)() as db:
        user = await UserRepository(db).get_by_username("dana")
    assert user.password_hash.startswith("$argon2id$")
    assert NEW not in user.password_hash


async def test_other_sessions_are_revoked_but_this_one_works(client, token):
    other_phone = (await log_in(client))["data"]["session_token"]
    assert await works(client, other_phone)

    await change(client, token)

    assert await works(client, token)
    assert error_code(await client(message("GET_MY_PROFILE", token=other_phone))) == 205


async def test_other_users_stay_logged_in(client, token):
    noa = await sign_up(client, "noa", "noa@example.com")
    await change(client, token)
    assert await works(client, noa)


async def test_wrong_old_password_is_201_and_changes_nothing(client, token):
    other_phone = (await log_in(client))["data"]["session_token"]

    response = await change(client, token, old="wrong-pass1")

    assert error_code(response) == 201
    assert (await log_in(client, password=OLD))["status"] == "SUCCESS"
    assert await works(client, other_phone)


@pytest.mark.parametrize("new", ["short1", "lettersonly", "12345678", "a1" * 65])
async def test_bad_new_password_is_106_and_changes_nothing(client, token, new):
    response = await change(client, token, new=new)

    assert error_code(response) == 106
    assert (await log_in(client, password=OLD))["status"] == "SUCCESS"


async def test_missing_or_wrong_type_is_102(client, token):
    missing = await client(message("CHANGE_PASSWORD", token=token, old_password=OLD))
    number = await change(client, token, new=12345678)
    assert error_code(missing) == 102
    assert error_code(number) == 102


async def test_change_password_needs_a_token(client, token):
    response = await client(
        message("CHANGE_PASSWORD", old_password=OLD, new_password=NEW)
    )
    assert error_code(response) == 204


# ---------- DELETE_ACCOUNT ----------


async def test_delete_account(client, token):
    other_phone = (await log_in(client))["data"]["session_token"]

    response = await delete(client, token)
    assert response["status"] == "SUCCESS"
    assert response["data"] == {}

    # Every token of the account is gone, and the login fails.
    assert error_code(await client(message("GET_MY_PROFILE", token=token))) == 205
    assert error_code(await client(message("GET_MY_PROFILE", token=other_phone))) == 205
    assert error_code(await log_in(client)) == 201


async def test_the_sessions_rows_are_deleted_too(client, token, engine):
    await delete(client, token)

    async with create_session_factory(engine)() as db:
        sessions = await db.scalar(select(func.count()).select_from(UserSession))
    assert sessions == 0  # ON DELETE CASCADE


async def test_the_email_and_username_can_sign_up_again(client, token):
    await delete(client, token)

    again = await client(message("REGISTER", username="dana", email=EMAIL, password=OLD))
    assert again["status"] == "SUCCESS"


async def test_wrong_password_is_201_and_keeps_the_account(client, token):
    response = await delete(client, token, password="wrong-pass1")

    assert error_code(response) == 201
    assert await works(client, token)
    assert (await log_in(client))["status"] == "SUCCESS"


async def test_delete_only_my_account(client, token):
    noa = await sign_up(client, "noa", "noa@example.com")
    await delete(client, token)

    assert await works(client, noa)
    assert (await log_in(client, "noa@example.com"))["status"] == "SUCCESS"


async def test_missing_password_is_102(client, token):
    response = await client(message("DELETE_ACCOUNT", token=token))
    assert error_code(response) == 102
    assert await works(client, token)


async def test_delete_account_needs_a_token(client, token):
    response = await client(message("DELETE_ACCOUNT", password=OLD))
    assert error_code(response) == 204
