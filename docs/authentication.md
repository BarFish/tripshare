# Building authentication: sign up, login, logout

Branch: `feature/authentication`. Merged into `main` only after step 15 works end to end.

This file records what is finished, and explains the ideas behind each part,
so every line can be explained and defended. The design reference is
`docs/מסמך_עיצוב.pdf` (Design v3); changes to it are in `docs/decisions.md`.

## Goal of this feature

- Sign up with username, email and password. Log in with email and password.
- Users are saved in PostgreSQL through the ORM (SQLAlchemy), as in the design.
- After login: a bottom nav bar (Home, Chat, Create, Search, Profile). Every
  page says "In development", except Profile, which shows the account name
  and a Log out button.
- The app stays logged in with a saved session token.
- Minimal look: light theme, white background, blue accent `#2563EB`.

Email verification comes next, as a separate feature (see `docs/decisions.md`).

## Progress

| Step | What | Status |
|---|---|---|
| 0 | Setup: CA and certificates, PostgreSQL, `.env` config, branch | Done |
| 1 | `data/db.py` + `data/models.py` (User, UserSession) | Done |
| 2 | Alembic setup + first migration (tables created) | Done |
| 3 | Repositories (database queries), first tests | Done |
| 4 | `protocol/errors.py` + `MessageParser.read_frame` | Done |
| 5 | `MessageParser.parse_request` + `MessageBuilder` (build responses) | Next |
| 6 | TLS server + dispatcher + `main.py` | |
| 7 | Password hashing (Argon2id) + session manager | |
| 8 | Validation + auth and user services (REGISTER, LOGIN, LOGOUT, GET_MY_PROFILE) | |
| 9 | App: libraries, CA asset, config, theme | |
| 10 | App: protocol codec (frames) | |
| 11 | App: API client over TLS | |
| 12 | App: token storage, User model, auth controller | |
| 13 | App: Login, Register, splash screens + router | |
| 14 | App: nav bar, "In development" pages, Profile with Log out | |
| 15 | End-to-end test on the emulator + README update | |

---

## Step 0: Setup

### What was done

- **PostgreSQL 19**, with a role `tripshare` that owns two databases:
  `tripshare` (real data) and `tripshare_test` (used only by tests).
- **Local CA and server certificate**, made by `certs/make_certs.ps1` with
  the settings in `certs/openssl.cnf`.
- **Config:** `server/.env` (secret, ignored by Git) and `server/.env.example`
  (in Git, no secrets). `server/config.py` reads them.
- **Check:** `python -m scripts.check_db` connects to both databases.
- **Secrets out of Git:** `.gitignore` ignores `*.key`, `*.pem`, `.env`.
- **Android:** the INTERNET permission in `AndroidManifest.xml`, for all builds.

### Explanations

**TLS.** TLS encrypts the connection between the app and the server, so nobody
on the network can read or change the messages. TripShare uses TLS 1.3 only;
older versions are refused.

**Certificate and CA.** A certificate proves "this public key belongs to this
server". A Certificate Authority (CA) signs certificates. We run our own small
CA:

- `ca.key` is the CA's private key. It is encrypted with a passphrase that only
  you know. Whoever has it can sign fake server certificates.
- `ca.crt` is the CA's public certificate. The app has a copy and trusts
  **only** it, so a certificate from any other source is rejected
  (protection against a man-in-the-middle).
- `server.key` + `server.crt` are the server's own key and certificate, signed
  by our CA.

The algorithm is ECDSA P-256 (small, fast keys). The CA is valid for 3 years
and the server certificate for 1 year. The server certificate is valid for the
names in its SAN list: `localhost`, `127.0.0.1` and `10.0.2.2` (the address of
the laptop as seen from the Android emulator). The real phone's IP is added
later by reissuing only the server certificate.

**`.env` and `config.py`.** Settings that differ per computer or are secret
(the DB password, ports, certificate paths) are in `server/.env`, which Git
ignores. `config.py` loads them with `python-dotenv` into a `Settings` object.
A missing required setting stops the server with a clear message. The password
field has `repr=False`, so printing the settings never shows it.

**Two databases.** Tests create and delete data freely. Running them on a
separate `tripshare_test` database means they can never damage real data.

---

## Step 1: Database engine and models

Files: `server/data/db.py`, `server/data/models.py`. Design §2.4, §4.11.

### What was done

- `create_engine(settings, test=False)`: the connection pool to PostgreSQL.
- `create_session_factory(engine)`: makes one database session per request.
- Two model classes that describe the tables `users` and `sessions` exactly as
  in §4.11. The SQL they generate was checked against the design.

### Explanations

**ORM (SQLAlchemy).** An Object-Relational Mapper lets Python work with tables
as classes and with rows as objects: `User(username="dana", ...)` instead of
writing `INSERT INTO users ...` by hand. SQLAlchemy always sends the values as
parameters, separate from the SQL text, which prevents SQL injection.

**asyncpg and async.** The server is built on `asyncio`, so it can serve many
clients at once while waiting for the network or the database. `asyncpg` is
the PostgreSQL driver that works with `asyncio`.

**Engine.** One per server. It keeps a pool of open connections, so a request
doesn't have to connect from scratch. `pool_pre_ping=True` checks a connection
before using it, so a PostgreSQL restart doesn't break the next request.

**Session (`AsyncSession`).** One per request: it collects the changes and
saves them together with `commit()`, or drops them with `rollback()`.
`expire_on_commit=False` keeps the objects readable after `commit()` without a
hidden extra query (which async code can't do).

**Models.**

- `Mapped[str]` means the column is `NOT NULL`; `Mapped[Optional[str]]` allows
  `NULL` (`bio`, `profile_photo_id`).
- `user_id` is a random UUID, not 1, 2, 3, so IDs can't be guessed
  (protection against IDOR, threat T6).
- `UNIQUE` on `username`, `email` and `token_hash`; `CHECK` rules for the
  username length (at least 3) and `account_type` (`public` or `private`). The
  database enforces these even if the code has a bug.
- `password_hash` stores only the Argon2id hash, never the password (T3).
- `token_hash` is `CHAR(64)`: the SHA-256 of the session token in hex. The
  token itself is never stored, so a stolen database can't be used to log in.
- `sessions.user_id` has `ON DELETE CASCADE`: deleting a user deletes their
  sessions too.
- `default=` is filled in by Python; `server_default=` is written into the
  table, so PostgreSQL fills it in (for example `created_at = now()`).
- `eager_defaults` reads back the values PostgreSQL filled in, in the same
  `INSERT` (with `RETURNING`).
- The class is `UserSession` because SQLAlchemy already has a class named
  `Session`; the table is still `sessions`.
- Table names are lowercase (`users`, not `Users`): PostgreSQL lowercases
  unquoted names anyway.
- `profile_photo_id` has no foreign key yet, because the Photos table doesn't
  exist. The foreign key is added with Photos.

**Naming convention.** Every constraint gets a fixed, readable name, like
`pk_users`, `uq_users_email` or `fk_sessions_user_id_users`. Alembic needs
exact names to change or drop a constraint later.

---

## Step 2: Alembic and the first migration

Files: `server/alembic.ini`, `server/migrations/env.py`,
`server/migrations/versions/e3e9f53f61cf_users_and_sessions.py`. Design §2.4.

### What was done

- Alembic set up with the async template.
- `alembic.ini` has **no database URL**: it is in Git, and the URL contains the
  password. `env.py` builds the URL from `config.py` instead.
- The first migration, `e3e9f53f61cf`, was generated from the models; its SQL
  was read and checked.
- `alembic upgrade head` was run: `tripshare` now has the `users`, `sessions`
  and `alembic_version` tables.

### Explanations

**What Alembic is.** Version control for the database's structure (tables and
columns, not the data), like Git is for code. `models.py` describes what the
tables should look like. PostgreSQL has the tables that really exist. Changing
`models.py` does not change PostgreSQL; Alembic brings the database up to date.

**Migration.** A small Python file with an ID and two functions:

- `upgrade()`: applies the change (here: create `users`, `sessions`, indexes).
- `downgrade()`: undoes it, in reverse order.

Each migration points to the one before it (`down_revision`), so they form a
chain. The first one has `down_revision = None`.

**`alembic_version`.** A one-row table in the database with the ID of the last
migration it ran. `alembic upgrade head` runs every migration after that one,
up to the newest ("head").

**Why the project needs it.** The database will change many times: email
verification adds columns to `users`, and then come Trips, Photos, Follows,
Comments and more. Each change becomes one migration. The alternatives are
worse:

- Typing `ALTER TABLE` in psql by hand: easy to forget, no record, different
  on every computer.
- Deleting and recreating the tables: all data is lost.
- `Base.metadata.create_all()`: creates missing tables but never changes
  existing ones.

**What it gives.**

- One command, `alembic upgrade head`, builds the same database on any computer.
- The schema history is in Git, next to the code that needs it.
- `alembic downgrade -1` undoes the last change.
- Each migration runs in one transaction (`BEGIN ... COMMIT`), so a failed
  migration leaves nothing half done.

**Commands.**

| Command (from `server/`, venv active) | What it does |
|---|---|
| `alembic revision --autogenerate -m "..."` | Compares models and database, writes a new migration file. Changes nothing in the database |
| `alembic upgrade head --sql` | Prints the SQL without running it |
| `alembic upgrade head` | Runs all migrations not applied yet |
| `alembic current` | Shows which migration the database is at |
| `alembic downgrade -1` | Undoes the last migration |

**In one sentence (for the defense).** SQLAlchemy models describe the tables in
code; Alembic keeps the real PostgreSQL schema in sync with them through
versioned, reversible migration files stored in Git, so every schema change is
recorded, repeatable and done without losing data.

---

## Step 3: Repositories and the first tests

Files: `server/data/user_repository.py`, `server/data/session_repository.py`,
`server/pytest.ini`, `server/tests/conftest.py`,
`server/tests/test_user_repository.py`, `server/tests/test_session_repository.py`.
Design §3.5.

### What was done

- `UserRepository`: `get_by_id`, `get_by_email`, `get_by_username`, `create`.
- `SessionRepository`: `create`, `get_by_hash`, `revoke`.
- 11 tests against `tripshare_test`; all pass (`pytest` from `server/`).
- The other §3.5 methods (`UserRepository.update`,
  `SessionRepository.delete_expired`) are added when a feature needs them.

### Explanations

**Repository.** The only class that queries one table. Services (step 8) call
`user_repo.get_by_email(...)` and never write queries themselves. So all the
SQL for a table is in one small file: easy to check, easy to test, and easy to
change without touching the rest of the server.

**Repositories never commit.** Each one gets the `AsyncSession` of the current
request. The service calls several repositories and then commits once, so one
request is one transaction: it is saved completely or not at all.

**`flush()` vs `commit()`.** `flush()` sends the `INSERT` to PostgreSQL now,
inside the open transaction, but doesn't save it for good. That way `create`
returns the user with `created_at` filled in, and a duplicate username or email
raises `IntegrityError` right there. `commit()` (in the service) makes it final.

**Queries are parameterized.** `select(User).where(User.email == email)` sends
the email separately from the SQL text, so input like `' OR 1=1 --` is just a
strange email, not SQL (no SQL injection).

**`get_by_hash` returns expired and revoked sessions too.** The repository only
fetches. Deciding whether a session is still valid is the SessionManager's job
(step 7), so that rule lives in one place.

**`revoke` keeps the row.** Logout sets `revoked = true` instead of deleting.
The token can't be used again, and the record stays for auditing.

**Testing setup.**

- `pytest.ini`: tests are in `tests/`; `server/` is on the import path;
  `asyncio_mode = auto` lets tests be `async def` (pytest-asyncio).
- `conftest.py` has two fixtures, which pytest passes to any test that names
  them as a parameter:
  - `engine`: connects to `tripshare_test`, checks it really is the test
    database, then drops and creates all tables, so every test starts empty.
  - `db_session`: one `AsyncSession`, like a single request gets.
- Tests use `create_all`, not Alembic: they need the tables, not the history.

**What the tests prove.**

| Test | Proves |
|---|---|
| create fills defaults | `user_id`, `account_type = 'public'`, `created_at` are filled in |
| get by id / email / username | all three lookups find the user |
| unknown user | returns `None`, no error |
| username case-sensitive | `Dana` doesn't find `dana` |
| duplicate email / username | the UNIQUE constraints reject them (`IntegrityError`) |
| short username | the CHECK constraint rejects 2 characters |
| session create + get by hash | a session is found by its token hash |
| unknown hash | returns `None` |
| revoke | `revoked` is really `true` in the database |
| delete user | `ON DELETE CASCADE` deletes their sessions |

---

## Step 4: Error codes and reading frames

Files: `server/protocol/errors.py`, `server/protocol/message_parser.py`,
`server/tests/test_message_parser.py`. Design §3.2, §4.2, §4.7.

### What was done

- `ErrorCode`: all 38 error codes of §4.7, with the same names and numbers.
- `ApiError(code, message)`: the exception that carries an error to the client.
- `MessageParser` (the class from §3.2) with `max_json_size = 65536` and
  `read_frame(reader)`.
- 8 tests; all 19 server tests pass.
- Decision: the code follows the class structure of §3.2 (`MessageParser`,
  later `MessageBuilder`) instead of the plan's plain functions.

### Explanations

**Why frames are needed.** TCP is a stream of bytes, not of messages. One
`send` from the app can arrive as several pieces, and two messages can arrive
in one piece. So every message is sent as a frame (§4.2): 4 bytes with the
body length (unsigned, big-endian), then the body (UTF-8 JSON). The reader
first reads the length, then exactly that many bytes, and gets back exactly
one message.

**`readexactly(n)`.** Waits until exactly `n` bytes have arrived, however many
pieces they come in. That is what puts a split frame back together (§4.2 says
to use it on the API connection).

**Size check before reading (security).** The length is checked against
65,536 bytes *before* the body is read. Without this, a client could send a
length of 4 GB and make the server wait for, and keep in memory, a huge
message (memory exhaustion, a denial-of-service). Too big →
`MESSAGE_TOO_LARGE` (104), and the server closes the connection: after a bad
length it can't know where the next frame starts (§4.2).

**Disconnects.** If the client closes the connection, `readexactly` raises
`IncompleteReadError`. `read_frame` returns `None`, which tells the server
(step 6) to stop serving that client. This covers both a clean close between
frames and a close in the middle of a frame.

**Return type.** §3.2 writes `read_frame -> Frame`. On the API connection a
frame is always JSON, so `read_frame` returns the body bytes; the JSON check
(must start with `{`, 101) is in `parse_request` (step 5).

**`ErrorCode` is an `IntEnum` with `@unique`.** Each error has a name and a
number, and `ErrorCode.EMAIL_EXISTS == 202`. `@unique` makes Python refuse to
start if two names share a number, so a typo can't merge two errors.

**`ApiError`.** Any code that finds a problem raises
`ApiError(ErrorCode.EMAIL_EXISTS, "Email is already registered")`. The
dispatcher (step 6) catches it and sends `{"code", "name", "message"}`. The
message goes to the client, so it never contains internal details.

**What the tests prove.**

| Test | Proves |
|---|---|
| one whole frame | the body is returned without the length prefix |
| split into 3 pieces (prefix cut in half) | a split frame is put back together |
| two frames in one piece | each read returns exactly one message |
| exactly 65,536 bytes | the limit itself is allowed |
| 65,537 with no body sent | 104 is raised *before* reading the body (otherwise the test would time out) |
| closed connection / closed mid-frame | `None`, no crash |
| error codes | spot checks against §4.7 and the count (38) |
