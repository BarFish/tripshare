"""Tests for SessionRepository, against tripshare_test."""

import hashlib
from datetime import datetime, timedelta, timezone

from data.models import User, UserSession
from data.session_repository import SessionRepository
from data.user_repository import UserRepository


def fake_hash(token: str) -> str:
    """64 hex characters, like the real SHA-256 of a token (step 7)."""
    return hashlib.sha256(token.encode()).hexdigest()


async def create_user(db_session) -> User:
    return await UserRepository(db_session).create(
        User(
            username="dana",
            email="dana@example.com",
            password_hash="not-a-real-hash",
            display_name="dana",
        )
    )


def new_session(user: User, token: str = "token-1") -> UserSession:
    return UserSession(
        user_id=user.user_id,
        token_hash=fake_hash(token),
        expires_at=datetime.now(timezone.utc) + timedelta(days=30),
    )


async def test_create_and_get_by_hash(db_session):
    user = await create_user(db_session)
    repo = SessionRepository(db_session)

    created = await repo.create(new_session(user))
    found = await repo.get_by_hash(fake_hash("token-1"))

    assert found is created
    assert found.user_id == user.user_id
    assert found.revoked is False  # database default


async def test_unknown_hash_returns_none(db_session):
    repo = SessionRepository(db_session)

    assert await repo.get_by_hash(fake_hash("never-issued")) is None


async def test_revoke_marks_session_in_database(db_session):
    user = await create_user(db_session)
    repo = SessionRepository(db_session)
    created = await repo.create(new_session(user))

    await repo.revoke(created.session_id)

    # Forget the objects in memory, so the next query reads the real row.
    db_session.expire_all()
    found = await repo.get_by_hash(fake_hash("token-1"))
    assert found.revoked is True


async def test_deleting_user_deletes_their_sessions(db_session):
    user = await create_user(db_session)
    repo = SessionRepository(db_session)
    await repo.create(new_session(user))

    # ON DELETE CASCADE on sessions.user_id.
    await db_session.delete(user)
    await db_session.flush()

    assert await repo.get_by_hash(fake_hash("token-1")) is None
