"""Database access for the users table (design 3.5, UserRepository)."""

import uuid
from typing import Optional

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from data.models import User


class UserRepository:
    """All queries on users go through this class.

    It uses the AsyncSession of the current request and never commits:
    the service that called it decides when the work is saved.
    """

    def __init__(self, session: AsyncSession) -> None:
        self._session = session

    async def get_by_id(self, user_id: uuid.UUID) -> Optional[User]:
        """Return the user with this ID, or None."""
        # session.get looks up by primary key.
        return await self._session.get(User, user_id)

    async def get_by_email(self, email: str) -> Optional[User]:
        """Return the user with exactly this email, or None.

        The caller passes the email already lowercased; this is an exact match.
        """
        # SQLAlchemy sends the email as a parameter, separate from the SQL
        # text, so it can't change the query (no SQL injection).
        result = await self._session.execute(select(User).where(User.email == email))
        return result.scalar_one_or_none()

    async def get_by_username(self, username: str) -> Optional[User]:
        """Return the user with exactly this username (case-sensitive), or None."""
        result = await self._session.execute(
            select(User).where(User.username == username)
        )
        return result.scalar_one_or_none()

    async def create(self, user: User) -> User:
        """Insert a new user and return it with the values the database filled in.

        flush sends the INSERT now, inside the current transaction, without
        committing. A duplicate username or email raises IntegrityError here.
        """
        self._session.add(user)
        await self._session.flush()
        return user

    async def delete(self, user: User) -> None:
        """Delete the user's row. PostgreSQL deletes their sessions too
        (ON DELETE CASCADE on sessions.user_id)."""
        await self._session.delete(user)
        await self._session.flush()
