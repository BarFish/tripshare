"""Connection to PostgreSQL (design §2.4).

One engine for the whole server; one AsyncSession per request.
The engine is created by a function, not at import time, so tests can
point it at the tripshare_test database instead.
"""

from sqlalchemy.ext.asyncio import (
    AsyncEngine,
    AsyncSession,
    async_sessionmaker,
    create_async_engine,
)

from config import Settings


def create_engine(settings: Settings, test: bool = False) -> AsyncEngine:
    """Create the engine: it owns a pool of asyncpg connections to PostgreSQL.

    pool_pre_ping checks a pooled connection before using it, so a
    PostgreSQL restart does not break the next request.
    """
    return create_async_engine(settings.database_url(test=test), pool_pre_ping=True)


def create_session_factory(engine: AsyncEngine) -> async_sessionmaker[AsyncSession]:
    """Return a factory that opens a new AsyncSession for each request.

    expire_on_commit=False keeps objects readable after commit. Without it,
    reading user.username after commit would need another database query.
    """
    return async_sessionmaker(engine, expire_on_commit=False)
