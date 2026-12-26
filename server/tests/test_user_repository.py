"""Tests for UserRepository, against tripshare_test."""

import pytest
from sqlalchemy.exc import IntegrityError

from data.models import User
from data.user_repository import UserRepository


def new_user(username: str = "dana", email: str = "dana@example.com") -> User:
    """A User object with test values. The hash is fake: hashing is step 7."""
    return User(
        username=username,
        email=email,
        password_hash="not-a-real-hash",
        display_name=username,
    )


async def test_create_fills_database_defaults(db_session):
    repo = UserRepository(db_session)

    user = await repo.create(new_user())

    assert user.user_id is not None
    assert user.account_type == "public"
    assert user.created_at is not None  # filled by PostgreSQL now()


async def test_get_by_id_email_and_username(db_session):
    repo = UserRepository(db_session)
    user = await repo.create(new_user())

    assert await repo.get_by_id(user.user_id) is user
    assert await repo.get_by_email("dana@example.com") is user
    assert await repo.get_by_username("dana") is user


async def test_unknown_user_returns_none(db_session):
    repo = UserRepository(db_session)

    assert await repo.get_by_email("nobody@example.com") is None
    assert await repo.get_by_username("nobody") is None


async def test_username_is_case_sensitive(db_session):
    repo = UserRepository(db_session)
    await repo.create(new_user(username="dana"))

    assert await repo.get_by_username("Dana") is None


async def test_duplicate_email_is_rejected_by_database(db_session):
    repo = UserRepository(db_session)
    await repo.create(new_user(username="dana", email="dana@example.com"))

    with pytest.raises(IntegrityError):
        await repo.create(new_user(username="other", email="dana@example.com"))


async def test_duplicate_username_is_rejected_by_database(db_session):
    repo = UserRepository(db_session)
    await repo.create(new_user(username="dana", email="dana@example.com"))

    with pytest.raises(IntegrityError):
        await repo.create(new_user(username="dana", email="other@example.com"))


async def test_short_username_is_rejected_by_database(db_session):
    repo = UserRepository(db_session)

    # The CHECK constraint ck_users_username_min_length (at least 3 chars).
    with pytest.raises(IntegrityError):
        await repo.create(new_user(username="ab"))
