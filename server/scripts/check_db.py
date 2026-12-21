"""Checks that the server can reach both PostgreSQL databases.

Run from the server folder, with the venv active:
    python -m scripts.check_db
"""

import asyncio

from sqlalchemy import text
from sqlalchemy.ext.asyncio import create_async_engine

from config import load_settings


async def check(test: bool) -> None:
    settings = load_settings()
    engine = create_async_engine(settings.database_url(test=test))
    try:
        async with engine.connect() as conn:
            database = await conn.scalar(text("SELECT current_database()"))
            user = await conn.scalar(text("SELECT current_user"))
            version = await conn.scalar(text("SHOW server_version"))
        print(f"OK: database {database}, user {user}, PostgreSQL {version}")
    finally:
        # Close the connection pool so the program can exit cleanly.
        await engine.dispose()


async def main() -> None:
    await check(test=False)
    await check(test=True)


if __name__ == "__main__":
    asyncio.run(main())
