"""Sign up, login, logout, password change and account delete
(design 3.4 AuthService)."""

import asyncio
import uuid
from dataclasses import dataclass

from sqlalchemy.exc import IntegrityError

from data.models import User
from data.user_repository import UserRepository
from protocol.errors import ApiError, ErrorCode
from security.password_hasher import PasswordHasher
from security.session_manager import SessionManager
from services.validation import validate_email, validate_password, validate_username


@dataclass(frozen=True)
class LoginResult:
    session_token: str
    user: User


# The same answer for a wrong password and an unknown email, so LOGIN
# can't be used to find out which emails are registered (design 4.15).
def wrong_credentials() -> ApiError:
    return ApiError(ErrorCode.INVALID_CREDENTIALS, "Wrong email or password")


class AuthService:
    """Works on one request's database session. It never commits."""

    # A real Argon2id hash of a password nobody uses. Made once, the first
    # time it is needed; login checks against it when the email is unknown.
    _dummy_hash: str | None = None

    def __init__(
        self,
        user_repo: UserRepository,
        session_manager: SessionManager,
        hasher: PasswordHasher,
    ) -> None:
        self.user_repo = user_repo
        self.session_manager = session_manager
        self.hasher = hasher

    async def register(self, username: str, email: str, password: str) -> User:
        """Create an account. Raises 106, 202 EMAIL_EXISTS or 203 USERNAME_EXISTS."""
        validate_username(username)
        validate_email(email)
        validate_password(password)
        # Stored lowercase: Bar@x.com and bar@x.com are one account.
        email = email.lower()

        # A clear error for the usual case...
        if await self.user_repo.get_by_email(email) is not None:
            raise ApiError(ErrorCode.EMAIL_EXISTS, "Email is already registered")
        if await self.user_repo.get_by_username(username) is not None:
            raise ApiError(ErrorCode.USERNAME_EXISTS, "Username is taken")

        # Argon2 takes ~0.1 s of CPU: run it in a thread, so the server keeps
        # serving other clients meanwhile.
        password_hash = await asyncio.to_thread(self.hasher.hash, password)

        try:
            return await self.user_repo.create(
                User(
                    username=username,
                    email=email,
                    password_hash=password_hash,
                    display_name=username,  # same as the username for now
                )
            )
        except IntegrityError as error:
            # ...and the UNIQUE constraints as the real guard: two sign ups
            # with the same email at the same moment both pass the checks
            # above, but the database accepts only one of them.
            if "uq_users_email" in str(error.orig):
                raise ApiError(ErrorCode.EMAIL_EXISTS, "Email is already registered")
            raise ApiError(ErrorCode.USERNAME_EXISTS, "Username is taken")

    async def login(self, email: str, password: str) -> LoginResult:
        """Check the password and create a session. Raises 201 on any failure."""
        user = await self.user_repo.get_by_email(email.lower())

        if user is None:
            # Unknown email: still run one Argon2 check, so the answer takes
            # as long as for a wrong password (no timing difference).
            await asyncio.to_thread(self.hasher.verify, self._get_dummy_hash(), password)
            raise wrong_credentials()

        if not await asyncio.to_thread(self.hasher.verify, user.password_hash, password):
            raise wrong_credentials()

        token = await self.session_manager.create_session(user.user_id)
        return LoginResult(session_token=token, user=user)

    async def logout(self, token: str) -> None:
        """Revoke the session of this token."""
        await self.session_manager.revoke_session(token)

    async def change_password(
        self,
        user_id: uuid.UUID,
        current_token: str,
        old_password: str,
        new_password: str,
    ) -> None:
        """Replace the password and revoke the user's other sessions.

        Raises 106 if the new password breaks the rules, 201 if the old one
        is wrong. The session that asked (current_token) stays logged in.
        """
        validate_password(new_password)
        user = await self._check_password(user_id, old_password)
        user.password_hash = await asyncio.to_thread(self.hasher.hash, new_password)
        await self.session_manager.revoke_other_sessions(user_id, current_token)

    async def delete_account(self, user_id: uuid.UUID, password: str) -> None:
        """Delete the user (their sessions go with it). Raises 201 if the
        password is wrong."""
        user = await self._check_password(user_id, password)
        await self.user_repo.delete(user)

    async def _check_password(self, user_id: uuid.UUID, password: str) -> User:
        """The user, if password is theirs; otherwise 201.

        A valid token alone isn't enough for these actions: someone holding
        a stolen token (or the phone, unlocked) must also know the password.
        """
        user = await self.user_repo.get_by_id(user_id)
        if user is None:
            raise ApiError(ErrorCode.USER_NOT_FOUND, "User not found")
        if not await asyncio.to_thread(self.hasher.verify, user.password_hash, password):
            raise ApiError(ErrorCode.INVALID_CREDENTIALS, "Wrong password")
        return user

    def _get_dummy_hash(self) -> str:
        if AuthService._dummy_hash is None:
            AuthService._dummy_hash = self.hasher.hash("dummy-password-0")
        return AuthService._dummy_hash
