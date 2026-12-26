"""Reading frames and requests from a client (design 3.2 MessageParser, 4.2, 4.3)."""

import asyncio
import json
import uuid
from typing import Any, Optional

from pydantic import BaseModel, ConfigDict, ValidationError, field_validator

from protocol.errors import ApiError, ErrorCode

# Frame = a 4-byte length (unsigned, big-endian) + a body of that many bytes.
LENGTH_PREFIX_SIZE = 4
PROTOCOL_VERSION = 1


class Request(BaseModel):
    """One request from the app, after it passed every structure check (4.3)."""

    # strict: no silent conversions ("1" is not accepted as the int 1).
    # extra="forbid": an unknown field is an error, not silently ignored.
    # frozen: a Request can't be changed after it was checked.
    model_config = ConfigDict(strict=True, extra="forbid", frozen=True)

    version: int
    request_id: str
    action: str
    session_token: Optional[str] = None  # required check is in the dispatcher
    payload: dict[str, Any]

    @field_validator("request_id")
    @classmethod
    def request_id_is_uuid(cls, value: str) -> str:
        uuid.UUID(value)  # raises ValueError if it isn't a UUID
        return value


class MessageParser:
    """Turns the bytes from the API connection into checked requests."""

    def __init__(self, max_json_size: int = 65536) -> None:
        self.max_json_size = max_json_size

    async def read_frame(self, reader: asyncio.StreamReader) -> Optional[bytes]:
        """Read one whole frame and return its body.

        Returns None when the client has closed the connection, so the
        caller stops serving it. Raises ApiError(MESSAGE_TOO_LARGE) when the
        length is too big; the caller then closes the connection, because
        the rest of the stream can't be trusted to start at a frame.
        """
        try:
            # readexactly waits until exactly n bytes arrived, so a frame
            # split by the network into several pieces is put back together.
            header = await reader.readexactly(LENGTH_PREFIX_SIZE)
            length = int.from_bytes(header, byteorder="big", signed=False)

            # Check the size before reading the body: a client can't make
            # the server wait for, or hold in memory, a huge message.
            if length > self.max_json_size:
                raise ApiError(
                    ErrorCode.MESSAGE_TOO_LARGE,
                    f"Message is larger than {self.max_json_size} bytes",
                )

            return await reader.readexactly(length)
        except asyncio.IncompleteReadError:
            # The connection closed before the frame was complete
            # (or before a new frame started): nothing more to read.
            return None

    def parse_request(self, body: bytes) -> Request:
        """Check a frame body and return it as a Request.

        Raises ApiError: 101 not JSON or not starting with '{',
        105 wrong version, 102 a field missing, of the wrong type or unknown.
        """
        # 101: a JSON request must start with '{' (4.2) and be valid UTF-8 JSON.
        if not body.startswith(b"{"):
            raise ApiError(ErrorCode.INVALID_JSON, "Message must be a JSON object")
        try:
            data = json.loads(body.decode("utf-8"))
        except (UnicodeDecodeError, json.JSONDecodeError):
            raise ApiError(ErrorCode.INVALID_JSON, "Message is not valid JSON")

        # From here the JSON was read, so echo its request_id in errors
        # when it is a string (the client matches responses by it).
        request_id = data.get("request_id")
        if not isinstance(request_id, str):
            request_id = None

        # 105 before 102: another version may have a different structure.
        # (bool is a subclass of int in Python, so True is excluded.)
        version = data.get("version")
        if isinstance(version, int) and not isinstance(version, bool):
            if version != PROTOCOL_VERSION:
                raise ApiError(
                    ErrorCode.UNSUPPORTED_VERSION,
                    f"Only protocol version {PROTOCOL_VERSION} is supported",
                    request_id,
                )

        # 102: pydantic checks every field and its type.
        try:
            return Request.model_validate(data)
        except ValidationError as error:
            # Name only the field, never the value (it could be a password).
            field = ".".join(str(part) for part in error.errors()[0]["loc"])
            raise ApiError(
                ErrorCode.INVALID_STRUCTURE, f"Invalid field: {field}", request_id
            )
