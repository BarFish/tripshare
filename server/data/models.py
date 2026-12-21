"""ORM models: one Python class per table (design §2.4, tables in §4.11).

Step 1 has only Users and Sessions. The other core tables come with their features.
"""

import uuid
from datetime import datetime
from typing import Optional

from sqlalchemy import (
    CHAR,
    Boolean,
    CheckConstraint,
    DateTime,
    ForeignKey,
    MetaData,
    String,
    Uuid,
    func,
    text,
)
from sqlalchemy.orm import DeclarativeBase, Mapped, mapped_column

# Fixed names for constraints and indexes, so every migration names them the same way.
NAMING_CONVENTION = {
    "pk": "pk_%(table_name)s",
    "fk": "fk_%(table_name)s_%(column_0_name)s_%(referred_table_name)s",
    "uq": "uq_%(table_name)s_%(column_0_name)s",
    "ck": "ck_%(table_name)s_%(constraint_name)s",
    "ix": "ix_%(table_name)s_%(column_0_name)s",
}


class Base(DeclarativeBase):
    """Parent of all models. Its metadata is the list of all our tables."""

    metadata = MetaData(naming_convention=NAMING_CONVENTION)


class User(Base):
    """Table Users (§4.11)."""

    __tablename__ = "users"
    __table_args__ = (
        CheckConstraint("char_length(username) >= 3", name="username_min_length"),
        CheckConstraint("account_type IN ('public', 'private')", name="account_type"),
    )
    # After INSERT, read back values PostgreSQL filled in (created_at)
    # in the same query, using RETURNING.
    __mapper_args__ = {"eager_defaults": True}

    # Mapped[X] means NOT NULL; Mapped[Optional[X]] means NULL is allowed.
    user_id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    username: Mapped[str] = mapped_column(String(30), unique=True)
    # Always stored lowercase; the service lowercases it before saving.
    email: Mapped[str] = mapped_column(String(255), unique=True)
    # Argon2id hash, never the password itself.
    password_hash: Mapped[str] = mapped_column(String(255))
    # Set to the username at sign up.
    display_name: Mapped[str] = mapped_column(String(50))
    bio: Mapped[Optional[str]] = mapped_column(String(300))
    # Foreign key to Photos is added when the Photos table exists.
    profile_photo_id: Mapped[Optional[uuid.UUID]] = mapped_column(Uuid)
    account_type: Mapped[str] = mapped_column(
        String(10), default="public", server_default="public"
    )
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now()
    )


class UserSession(Base):
    """Table Sessions (§4.11). Not named Session: SQLAlchemy has a class with that name."""

    __tablename__ = "sessions"
    __mapper_args__ = {"eager_defaults": True}

    session_id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    # Deleting a user deletes their sessions too (ON DELETE CASCADE).
    user_id: Mapped[uuid.UUID] = mapped_column(
        Uuid, ForeignKey("users.user_id", ondelete="CASCADE"), index=True
    )
    # SHA-256 of the token as 64 hex characters. The token itself is never stored.
    token_hash: Mapped[str] = mapped_column(CHAR(64), unique=True)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now()
    )
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), index=True)
    revoked: Mapped[bool] = mapped_column(
        Boolean, default=False, server_default=text("false")
    )
