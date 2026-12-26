"""Tests for SessionManager, against tripshare_test."""

from datetime import datetime, timedelta, timezone

import pytest

from data.models import User
from data.session_repository import SessionRepository
from data.user_repository import UserRepository
from protocol.errors import ApiError, ErrorCode
from security.session_manager import SessionManager, hash_token


@pytest.fixture
async def user(db_session) -> User:
    return await UserRepository(db_session).create(
        User(
            username="dana",
            email="dana@example.com",
            password_hash="not-a-real-hash",
            display_name="dana",
        )
    )


@pytest.fixture
def manager(db_session) -> SessionManager:
    return SessionManager(SessionRepository(db_session))


async def test_token_is_random_and_only_its_hash_is_stored(manager, user):
    token = await manager.create_session(user.user_id)
    other = await manager.create_session(user.user_id)

    assert len(token) == 43  # token_urlsafe(32)
    assert token != other
    stored = await manager.session_repo.get_by_hash(hash_token(token))
    assert stored.token_hash == hash_token(token)
    assert len(stored.token_hash) == 64
    assert stored.token_hash != token


async def test_session_expires_in_30_days(manager, user):
    token = await manager.create_session(user.user_id)
    stored = await manager.session_repo.get_by_hash(hash_token(token))

    expected = datetime.now(timezone.utc) + timedelta(days=30)
    assert abs(stored.expires_at - expected) < timedelta(minutes=1)


async def test_valid_token_returns_user_id(manager, user):
    token = await manager.create_session(user.user_id)

    assert await manager.validate_token(token) == user.user_id


async def test_unknown_token_is_205(manager):
    with pytest.raises(ApiError) as error:
        await manager.validate_token("never-issued")
    assert error.value.code == ErrorCode.SESSION_INVALID


async def test_revoked_token_is_205(manager, user, db_session):
    token = await manager.create_session(user.user_id)

    await manager.revoke_session(token)
    db_session.expire_all()  # read the row from the database again

    with pytest.raises(ApiError) as error:
        await manager.validate_token(token)
    assert error.value.code == ErrorCode.SESSION_INVALID


async def test_expired_token_is_206(manager, user):
    token = await manager.create_session(user.user_id)
    stored = await manager.session_repo.get_by_hash(hash_token(token))
    stored.expires_at = datetime.now(timezone.utc) - timedelta(seconds=1)

    with pytest.raises(ApiError) as error:
        await manager.validate_token(token)
    assert error.value.code == ErrorCode.SESSION_EXPIRED


async def test_revoking_unknown_token_does_nothing(manager):
    await manager.revoke_session("never-issued")  # no error
