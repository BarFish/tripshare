"""Shared test fixtures. pytest loads this file before the tests.

Tests use only the tripshare_test database, never the real one.
"""

import pytest

from config import load_settings
from data.db import create_engine, create_session_factory
from data.models import Base


@pytest.fixture
async def engine():
    """An engine for tripshare_test, with empty tables for each test."""
    settings = load_settings()
    test_engine = create_engine(settings, test=True)

    # Safety check: stop before dropping tables in any other database.
    assert test_engine.url.database == settings.test_db_name

    # Drop and create every table: each test starts from an empty database.
    # create_all is fine here; the real database is built by Alembic.
    async with test_engine.begin() as conn:
        await conn.run_sync(Base.metadata.drop_all)
        await conn.run_sync(Base.metadata.create_all)

    yield test_engine
    await test_engine.dispose()


@pytest.fixture
async def db_session(engine):
    """One AsyncSession, like the one a single request will get."""
    factory = create_session_factory(engine)
    async with factory() as session:
        yield session
