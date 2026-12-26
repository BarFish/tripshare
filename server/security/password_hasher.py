"""Password hashing with Argon2id (design 3.3 PasswordHasher, threat T3)."""

import argon2
from argon2.exceptions import InvalidHashError, VerificationError


class PasswordHasher:
    """Hashes passwords before they are saved, and checks them at login.

    Argon2id is slow on purpose and uses a lot of memory, so guessing
    passwords from a stolen database is very expensive. Each hash has its
    own random salt, so two users with the same password get different
    hashes. argon2-cffi's defaults follow RFC 9106 (64 MiB, 3 passes).

    Both methods take tens of milliseconds of CPU. Async code calls them
    with asyncio.to_thread, so the server keeps serving other clients.
    """

    def __init__(self, hasher: argon2.PasswordHasher | None = None) -> None:
        # The default Argon2 type of argon2-cffi is Argon2id.
        self.hasher = hasher or argon2.PasswordHasher()

    def hash(self, password: str) -> str:
        """Return a hash like '$argon2id$v=19$m=65536,t=3,p=4$<salt>$<hash>'.

        The parameters and the salt are stored inside the string itself,
        so verify needs nothing else.
        """
        return self.hasher.hash(password)

    def verify(self, password_hash: str, password: str) -> bool:
        """True if the password matches the hash, otherwise False."""
        try:
            return self.hasher.verify(password_hash, password)
        except (VerificationError, InvalidHashError):
            # VerificationError: wrong password (VerifyMismatchError) or a
            # failed check. InvalidHashError: the stored value isn't a hash.
            return False
