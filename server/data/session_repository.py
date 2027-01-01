"""Database access for the sessions table (design 3.5, SessionRepository)."""

import uuid
from typing import Optional

from sqlalchemy import select, update
from sqlalchemy.ext.asyncio import AsyncSession

from data.models import UserSession


class SessionRepository:
    """All queries on sessions go through this class. It never commits."""

    def __init__(self, session: AsyncSession) -> None:
        self._session = session

    async def create(self, user_session: UserSession) -> UserSession:
        """Insert a new login session and return it."""
        self._session.add(user_session)
        await self._session.flush()
        return user_session

    async def get_by_hash(self, token_hash: str) -> Optional[UserSession]:
        """Return the session with this token hash, or None.

        Only the SHA-256 of a token is ever stored, so we look up by hash.
        Expired or revoked sessions are returned too: checking them is the
        SessionManager's job (step 7).
        """
        result = await self._session.execute(
            select(UserSession).where(UserSession.token_hash == token_hash)
        )
        return result.scalar_one_or_none()

    async def revoke(self, session_id: uuid.UUID) -> None:
        """Mark a session as revoked (logout). The row is kept, not deleted."""
        await self._session.execute(
            update(UserSession)
            .where(UserSession.session_id == session_id)
            .values(revoked=True)
        )

    async def revoke_others(self, user_id: uuid.UUID, keep_hash: str) -> None:
        """Revoke every session of the user except the one with keep_hash.

        One UPDATE for all of them, used after a password change.
        """
        await self._session.execute(
            update(UserSession)
            .where(
                UserSession.user_id == user_id,
                UserSession.token_hash != keep_hash,
                UserSession.revoked.is_(False),
            )
            .values(revoked=True)
        )
