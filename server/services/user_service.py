"""Profiles (design 3.4 UserService)."""

import uuid
from typing import Any

from data.models import User
from data.user_repository import UserRepository
from protocol.errors import ApiError, ErrorCode
from services.validation import clean_bio, clean_display_name, validate_account_type

# The fields UPDATE_PROFILE may change. Anything else in the payload is ignored.
PROFILE_FIELDS = ("display_name", "bio", "account_type")


class UserService:
    """Works on one request's database session. It never commits."""

    def __init__(self, user_repo: UserRepository) -> None:
        self.user_repo = user_repo

    async def get_profile(self, viewer_id: uuid.UUID, user_id: uuid.UUID) -> User:
        """The profile of user_id, as seen by viewer_id. Raises 401 if not found.

        GET_MY_PROFILE calls it with viewer_id == user_id. What a viewer may
        see of a private account is checked here when GET_PROFILE is added.
        """
        user = await self.user_repo.get_by_id(user_id)
        if user is None:
            raise ApiError(ErrorCode.USER_NOT_FOUND, "User not found")
        return user

    async def get_counts(self, user_id: uuid.UUID) -> dict[str, int]:
        """The 3 numbers on the profile. All 0 until their tables exist."""
        return {
            "trips": 0,  # Trips feature: published trips of user_id
            "followers": 0,  # Follows feature: accepted follows of user_id
            "following": 0,  # Follows feature: accepted follows by user_id
        }

    async def get_visited_countries(self, user_id: uuid.UUID) -> list[str]:
        """ISO codes (e.g. "FR") of the countries of the user's published
        trips, for the glowing map. Empty until the Trips feature."""
        return []

    async def update_profile(self, user_id: uuid.UUID, changes: dict[str, Any]) -> User:
        """Change only the fields in `changes` (a subset of PROFILE_FIELDS).

        Raises 102 if nothing to change or a field has the wrong type, and
        106 if a value breaks its rule. Every field is checked before any is
        changed, so a bad request changes nothing.
        """
        if not changes:
            raise ApiError(
                ErrorCode.INVALID_STRUCTURE,
                "Send at least one of: display_name, bio, account_type",
            )

        # 1. Check and clean every value first.
        clean: dict[str, Any] = {}
        if "display_name" in changes:
            clean["display_name"] = clean_display_name(changes["display_name"])
        if "bio" in changes:
            clean["bio"] = clean_bio(changes["bio"])  # None clears it
        if "account_type" in changes:
            clean["account_type"] = validate_account_type(changes["account_type"])

        # 2. Then change the user. SQLAlchemy sees the new values and sends
        # the UPDATE when the dispatcher commits.
        user = await self.get_profile(user_id, user_id)
        for field, value in clean.items():
            setattr(user, field, value)
        return user
