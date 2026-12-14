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

## Who writes the code
- Claude writes all the code, server and app. No TODO(me) parts.
- Build one feature at a time, in small steps. Explain each step line by line
  before committing, so I can explain and defend every line.
- Steps that need my secrets are mine: the CA passphrase, DB role passwords.
- Write tests with the code (pytest, flutter test) and run them before each commit.