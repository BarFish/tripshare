"""Starts the TripShare API server. Run from server/: python main.py"""

import asyncio
import logging

from config import load_settings
from data.db import create_engine, create_session_factory
from network.dispatcher import RequestDispatcher
from network.routes import build_routes
from network.tcp_server import TcpServer, create_ssl_context

logger = logging.getLogger("tripshare")


async def main() -> None:
    settings = load_settings()

    # Database: one engine (connection pool) for the whole server.
    engine = create_engine(settings)
    session_factory = create_session_factory(engine)

    # action name -> handler (REGISTER, LOGIN, LOGOUT, GET_MY_PROFILE).
    dispatcher = RequestDispatcher(build_routes(), session_factory)

    ssl_context = create_ssl_context(settings.tls_cert, settings.tls_key)
    server = TcpServer(settings.host, settings.api_port, ssl_context, dispatcher)

    await server.start()
    logger.info("API server listening on %s:%s (TLS 1.3)", settings.host, server.port)
    try:
        await server.serve_forever()
    finally:
        # Runs on Ctrl+C too: close the clients, then the database pool.
        await server.stop()
        await engine.dispose()
        logger.info("Server stopped")


if __name__ == "__main__":
    logging.basicConfig(
        level=logging.INFO,
        format="%(asctime)s %(levelname)s %(name)s: %(message)s",
    )
    try:
        asyncio.run(main())
    except KeyboardInterrupt:
        pass  # Ctrl+C: the finally block above already cleaned up
