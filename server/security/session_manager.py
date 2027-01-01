"""Login sessions: create, check and revoke tokens (design 3.3 SessionManager)."""

import hashlib
import secrets
import uuid
from datetime import datetime, timedelta, timezone

from data.models import UserSession
from data.session_repository import SessionRepository
from protocol.errors import ApiError, ErrorCode


def hash_token(token: str) -> str:
    """SHA-256 of the token, as 64 hex characters (sessions.token_hash).

    A fast hash is enough here, unlike passwords: the token is 256 random
    bits, so it can't be guessed. And with no salt, the same token always
    gives the same hash, so the session can be found by it.
    """
    return hashlib.sha256(token.encode("utf-8")).hexdigest()


class SessionManager:
    """Works on the request's database session through SessionRepository.

    It never commits: the caller commits at the end of the request.
    """

    def __init__(self, session_repo: SessionRepository, ttl_days: int = 30) -> None:
        self.session_repo = session_repo
        self.ttl_days = ttl_days

    async def create_session(self, user_id: uuid.UUID) -> str:
        """Create a session and return its token. Only the hash is stored.

        The token is returned to the app once (in the LOGIN response) and
        is never saved or logged on the server.
        """
        # 32 random bytes from the OS's secure generator, as URL-safe text
        # (43 characters).
        token = secrets.token_urlsafe(32)
        await self.session_repo.create(
            UserSession(
                user_id=user_id,
                token_hash=hash_token(token),
                expires_at=datetime.now(timezone.utc) + timedelta(days=self.ttl_days),
            )
        )
        return token

    async def validate_token(self, token: str) -> uuid.UUID:
        """Return the user of a valid token.

        Raises ApiError: 205 if the token is unknown or revoked,
        206 if it has expired.
        """
        session = await self.session_repo.get_by_hash(hash_token(token))
        if session is None or session.revoked:
            raise ApiError(ErrorCode.SESSION_INVALID, "Session is not valid")
        if session.expires_at <= datetime.now(timezone.utc):
            raise ApiError(ErrorCode.SESSION_EXPIRED, "Session has expired")
        return session.user_id

    async def revoke_session(self, token: str) -> None:
        """Revoke the token's session (logout). An unknown token does nothing."""
        session = await self.session_repo.get_by_hash(hash_token(token))
        if session is not None:
            await self.session_repo.revoke(session.session_id)

    async def revoke_other_sessions(self, user_id: uuid.UUID, keep_token: str) -> None:
        """Log the user out everywhere except on keep_token (the device
        that asked). After a password change, a thief who had a token
        loses it, while the user stays logged in."""
        await self.session_repo.revoke_others(user_id, hash_token(keep_token))
