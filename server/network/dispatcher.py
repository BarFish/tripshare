"""Routing a request to its handler (design 3.2 RequestDispatcher)."""

import logging
import uuid
from dataclasses import dataclass
from typing import Any, Awaitable, Callable, Optional

from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker

from data.session_repository import SessionRepository
from network.client_connection import ClientConnection
from protocol.errors import ApiError, ErrorCode
from protocol.message_builder import MessageBuilder
from protocol.message_parser import Request
from security.session_manager import SessionManager

logger = logging.getLogger(__name__)


@dataclass(frozen=True)
class RequestContext:
    """What a handler gets: the request, its database session, and the user.

    user_id is None only for the public actions (REGISTER, LOGIN).
    """

    request: Request
    db: AsyncSession
    user_id: Optional[uuid.UUID]


# A handler is an async function: RequestContext in, the response data out.
Handler = Callable[[RequestContext], Awaitable[dict[str, Any]]]


class RequestDispatcher:
    # The only actions allowed without a session token (design 4.3).
    PUBLIC_ACTIONS = frozenset({"REGISTER", "LOGIN"})

    def __init__(
        self,
        routes: dict[str, Handler],
        session_factory: async_sessionmaker[AsyncSession],
    ) -> None:
        self.routes = routes
        self.session_factory = session_factory
        self.builder = MessageBuilder()

    async def dispatch(self, conn: ClientConnection, request: Request) -> None:
        """Run one request and send exactly one response."""
        handler = self.routes.get(request.action)
        if handler is None:
            logger.info("%s %s -> UNKNOWN_ACTION", conn.peer, request.request_id)
            await conn.send_json(
                self.builder.build_error(
                    request.request_id, ErrorCode.UNKNOWN_ACTION, "Unknown action"
                )
            )
            return

        # One database session per request. If the handler doesn't reach
        # commit, closing the session rolls everything back: a failed
        # request leaves nothing half saved.
        async with self.session_factory() as db:
            try:
                user_id = None
                if request.action not in self.PUBLIC_ACTIONS:
                    user_id = await self.authenticate(db, request.session_token)
                    conn.user_id = user_id
                data = await handler(RequestContext(request, db, user_id))
                await db.commit()
            except ApiError as error:
                # An expected error: tell the client which one.
                logger.info(
                    "%s %s %s -> %s",
                    conn.peer, request.action, request.request_id, error.code.name,
                )
                response = self.builder.build_error(
                    request.request_id, error.code, error.message
                )
            except Exception:
                # A bug or an outage. The traceback goes to the server log
                # only (never the payload or the token); the client gets 107.
                logger.exception(
                    "%s %s %s -> INTERNAL_ERROR",
                    conn.peer, request.action, request.request_id,
                )
                response = self.builder.build_error(
                    request.request_id, ErrorCode.INTERNAL_ERROR, "Internal server error"
                )
            else:
                logger.info(
                    "%s %s %s -> OK", conn.peer, request.action, request.request_id
                )
                response = self.builder.build_ok(request.request_id, data)

        await conn.send_json(response)

    async def authenticate(self, db: AsyncSession, token: Optional[str]) -> uuid.UUID:
        """Return the user of the token. Raises ApiError 204, 205 or 206.

        The SessionManager is made per request because it works on this
        request's database session.
        """
        if not token:
            raise ApiError(ErrorCode.SESSION_REQUIRED, "session_token is required")
        return await SessionManager(SessionRepository(db)).validate_token(token)
