"""Server settings, read from server/.env (see .env.example)."""

import os
from dataclasses import dataclass, field
from pathlib import Path

from dotenv import load_dotenv
from sqlalchemy import URL

# The folder this file is in, so paths work from any working directory.
SERVER_DIR = Path(__file__).resolve().parent

# Copy the values from server/.env into os.environ.
# Values already set in the real environment are not overwritten.
load_dotenv(SERVER_DIR / ".env")


def _require(name: str) -> str:
    """Return a setting that has no safe default, or stop with a clear message."""
    value = os.environ.get(name)
    if not value:
        raise RuntimeError(f"Missing setting {name} in server/.env (see .env.example)")
    return value


@dataclass(frozen=True)
class Settings:
    db_host: str
    db_port: int
    db_name: str
    test_db_name: str
    db_user: str
    # repr=False: printing the settings never shows the password.
    db_password: str = field(repr=False)
    host: str = "127.0.0.1"
    api_port: int = 8443
    image_port: int = 8444
    tls_cert: Path = SERVER_DIR / "../certs/server.crt"
    tls_key: Path = SERVER_DIR / "../certs/server.key"

    def database_url(self, test: bool = False) -> URL:
        """Connection address for SQLAlchemy with the asyncpg driver.

        URL.create builds it from parts, so special characters in the
        password need no manual escaping.
        """
        return URL.create(
            drivername="postgresql+asyncpg",
            username=self.db_user,
            password=self.db_password,
            host=self.db_host,
            port=self.db_port,
            database=self.test_db_name if test else self.db_name,
        )


def load_settings() -> Settings:
    """Build the settings from the environment."""
    return Settings(
        db_host=os.environ.get("DB_HOST", "localhost"),
        db_port=int(os.environ.get("DB_PORT", "5432")),
        db_name=os.environ.get("DB_NAME", "tripshare"),
        test_db_name=os.environ.get("TEST_DB_NAME", "tripshare_test"),
        db_user=os.environ.get("DB_USER", "tripshare"),
        db_password=_require("DB_PASSWORD"),
        host=os.environ.get("HOST", "127.0.0.1"),
        api_port=int(os.environ.get("API_PORT", "8443")),
        image_port=int(os.environ.get("IMAGE_PORT", "8444")),
        tls_cert=(SERVER_DIR / _require("TLS_CERT")).resolve(),
        tls_key=(SERVER_DIR / _require("TLS_KEY")).resolve(),
    )
