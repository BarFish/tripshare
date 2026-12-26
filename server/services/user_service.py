"""Profiles (design 3.4 UserService)."""

import uuid

from data.models import User
from data.user_repository import UserRepository
from protocol.errors import ApiError, ErrorCode


class UserService:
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
