"""The actions the server knows: action name -> handler (design 4.4).

A handler reads the payload, calls a service, and returns the response data.
"""

from typing import Any

from data.models import User
from data.session_repository import SessionRepository
from data.user_repository import UserRepository
from network.dispatcher import Handler, RequestContext
from security.password_hasher import PasswordHasher
from security.session_manager import SessionManager
from services.auth_service import AuthService
from services.user_service import PROFILE_FIELDS, UserService
from services.validation import require_str

# One hasher for the whole server: it holds only the Argon2 settings.
password_hasher = PasswordHasher()


def auth_service(ctx: RequestContext) -> AuthService:
    """An AuthService on this request's database session."""
    return AuthService(
        UserRepository(ctx.db),
        SessionManager(SessionRepository(ctx.db)),
        password_hasher,
    )


def user_service(ctx: RequestContext) -> UserService:
    """A UserService on this request's database session."""
    return UserService(UserRepository(ctx.db))


def user_json(user: User) -> dict[str, Any]:
    """The `user` object of LOGIN (design 4.5). No email or password hash."""
    return {
        "user_id": str(user.user_id),
        "username": user.username,
        "display_name": user.display_name,
        "account_type": user.account_type,
    }


def profile_json(user: User) -> dict[str, Any]:
    """The `profile` object of GET_MY_PROFILE and UPDATE_PROFILE."""
    return {
        **user_json(user),
        "bio": user.bio,
        "profile_photo_id": str(user.profile_photo_id) if user.profile_photo_id else None,
    }


async def register(ctx: RequestContext) -> dict[str, Any]:
    payload = ctx.request.payload
    user = await auth_service(ctx).register(
        require_str(payload, "username"),
        require_str(payload, "email"),
        require_str(payload, "password"),
    )
    return {"user_id": str(user.user_id)}


async def login(ctx: RequestContext) -> dict[str, Any]:
    payload = ctx.request.payload
    result = await auth_service(ctx).login(
        require_str(payload, "email"), require_str(payload, "password")
    )
    return {"session_token": result.session_token, "user": user_json(result.user)}


async def logout(ctx: RequestContext) -> dict[str, Any]:
    # The dispatcher already checked this token, so it is a valid session.
    await auth_service(ctx).logout(ctx.request.session_token)
    return {}


async def get_my_profile(ctx: RequestContext) -> dict[str, Any]:
    service = user_service(ctx)
    user = await service.get_profile(ctx.user_id, ctx.user_id)
    return {
        "profile": profile_json(user),
        "counts": await service.get_counts(user.user_id),
        "visited_countries": await service.get_visited_countries(user.user_id),
    }


async def update_profile(ctx: RequestContext) -> dict[str, Any]:
    payload = ctx.request.payload
    # Only the fields that were sent: a missing field stays as it is, while
    # "bio": null is sent on purpose and clears the bio.
    changes = {field: payload[field] for field in PROFILE_FIELDS if field in payload}
    user = await user_service(ctx).update_profile(ctx.user_id, changes)
    return {"profile": profile_json(user)}


async def change_password(ctx: RequestContext) -> dict[str, Any]:
    payload = ctx.request.payload
    await auth_service(ctx).change_password(
        ctx.user_id,
        ctx.request.session_token,
        require_str(payload, "old_password"),
        require_str(payload, "new_password"),
    )
    return {}


async def delete_account(ctx: RequestContext) -> dict[str, Any]:
    await auth_service(ctx).delete_account(
        ctx.user_id, require_str(ctx.request.payload, "password")
    )
    return {}


def build_routes() -> dict[str, Handler]:
    return {
        "REGISTER": register,
        "LOGIN": login,
        "LOGOUT": logout,
        "GET_MY_PROFILE": get_my_profile,
        "UPDATE_PROFILE": update_profile,
        "CHANGE_PASSWORD": change_password,
        "DELETE_ACCOUNT": delete_account,
    }
