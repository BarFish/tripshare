"""Alembic environment: how Alembic connects and which tables it knows.

Run from server/ (alembic.ini has prepend_sys_path = ., so config.py
and the data package can be imported).
"""

import asyncio
from logging.config import fileConfig

from sqlalchemy import pool
from sqlalchemy.engine import Connection
from sqlalchemy.ext.asyncio import create_async_engine

from alembic import context

from config import load_settings
from data.models import Base

# The Alembic Config object: gives access to the values in alembic.ini.
config = context.config

# Set up Python logging from the [loggers] part of alembic.ini.
if config.config_file_name is not None:
    fileConfig(config.config_file_name)

# All our tables. Autogenerate compares this with the real database.
target_metadata = Base.metadata

# The URL comes from config.py (password from server/.env), never from
# alembic.ini, so no password is ever stored in Git.
DATABASE_URL = load_settings().database_url()


def run_migrations_offline() -> None:
    """Offline mode (alembic upgrade head --sql): print the SQL, don't run it.

    No connection is made; the URL only tells Alembic the dialect
    (PostgreSQL), so the SQL is written in PostgreSQL syntax.
    """
    context.configure(
        url=DATABASE_URL,
        target_metadata=target_metadata,
        literal_binds=True,
        dialect_opts={"paramstyle": "named"},
    )

    with context.begin_transaction():
        context.run_migrations()


def do_run_migrations(connection: Connection) -> None:
    """Run the migrations on one open connection, inside one transaction."""
    context.configure(connection=connection, target_metadata=target_metadata)

    with context.begin_transaction():
        context.run_migrations()


async def run_async_migrations() -> None:
    """Online mode: connect with asyncpg and run the migrations.

    NullPool: Alembic runs once and exits, so it needs no connection pool.
    run_sync: Alembic's migration code is synchronous, so it runs inside
    the async connection through run_sync.
    """
    connectable = create_async_engine(DATABASE_URL, poolclass=pool.NullPool)

    async with connectable.connect() as connection:
        await connection.run_sync(do_run_migrations)

    await connectable.dispose()


def run_migrations_online() -> None:
    """Online mode entry point: start the asyncio event loop."""
    asyncio.run(run_async_migrations())


if context.is_offline_mode():
    run_migrations_offline()
else:
    run_migrations_online()
