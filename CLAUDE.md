# TripShare
Final-year cyber project. Android app (Flutter) + Python server + PostgreSQL.
Reference: docs/ (Design v3). If code and design conflict, stop and ask me.

## How we work
- Every decision goes through me. Ask; never assume or add a library without approval.
- I must be able to explain every line. Write small steps and explain them.
- Plan first, then code. Small commits.

## Fixed rules
- TCP sockets with TLS 1.3 only. No HTTP or WebSocket to our server.
- API server: asyncio, port 8443, JSON with a 4-byte length prefix.
- Image server: socket + ssl + threading, port 8444, same process, no DB access.
- SQLAlchemy + asyncpg, Alembic migrations. Argon2 for passwords.
- Own local CA, trusted by the app. UI in English.

## My parts
- In algorithm and networking code, leave key parts for me to write.
  Mark them TODO(me), explain what each must do, then review my code.
- Don't leave design parts (screens, layout, styling) for me. Write those yourself.
- After I write a part, test it. If it fails, give hints before giving the solution.