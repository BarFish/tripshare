"""Building responses to send to the client (design 3.2 MessageBuilder, 4.3)."""

import json
from typing import Any, Optional

from protocol.errors import ErrorCode
from protocol.message_parser import LENGTH_PREFIX_SIZE, PROTOCOL_VERSION


class MessageBuilder:
    """Builds whole response frames (length prefix + JSON), ready to send."""

    def __init__(self, version: int = PROTOCOL_VERSION) -> None:
        self.version = version

    def build_ok(self, request_id: str, data: dict[str, Any]) -> bytes:
        """A SUCCESS response with the action's result."""
        return self._frame(
            {
                "version": self.version,
                "request_id": request_id,
                "status": "SUCCESS",
                "data": data,
            }
        )

    def build_error(
        self, request_id: Optional[str], error: ErrorCode, message: str
    ) -> bytes:
        """An ERROR response. request_id is None if the request couldn't be read."""
        return self._frame(
            {
                "version": self.version,
                "request_id": request_id,
                "status": "ERROR",
                "error": {"code": error.value, "name": error.name, "message": message},
            }
        )

    def _frame(self, message: dict[str, Any]) -> bytes:
        """JSON as UTF-8, with the 4-byte big-endian length in front (4.2)."""
        body = json.dumps(message, ensure_ascii=False).encode("utf-8")
        return len(body).to_bytes(LENGTH_PREFIX_SIZE, byteorder="big") + body
