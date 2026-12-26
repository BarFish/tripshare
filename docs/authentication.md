# Building authentication: sign up, login, logout

Branch `feature/authentication`, merged into `main` after step 15.

**Goal:** sign up (username, email, password) and log in (email, password),
users saved in PostgreSQL. After login: a bottom nav bar with 5 tabs marked
"In development"; Profile shows the name and a Log out button. Light, minimal
design, blue accent `#2563EB`.

## Progress

| Step | What | Status |
|---|---|---|
| 0 | Setup: certificates, PostgreSQL, `.env` | Done |
| 1 | Database engine + models | Done |
| 2 | Alembic + first migration | Done |
| 3 | Repositories + first tests | Done |
| 4 | Error codes + reading frames | Done |
| 5 | Parsing requests + building responses | Done |
| 6 | Password hashing + session manager | Done |
| 7 | TLS server + dispatcher + `main.py` | Done |
| 8 | Validation + REGISTER, LOGIN, LOGOUT, GET_MY_PROFILE | Done |
| 9 | App setup: libraries, CA asset, config, theme | Done |
| 10 | App: frame encoder/decoder (`ProtocolCodec`) | Done |
| 11 | App: API client (TLS 1.3, our CA only) | Done |
| 12 | App: token storage + login state (`AuthController`) | Done |
| 13 | App: Login, Register, splash + router | Done |
| 14 | App: nav bar, "In development" pages, Profile | Done |
| 15 | README "How to run" + end-to-end test on the emulator | README done; emulator check next |

Run the server tests from `server/` (venv active): `pytest`.

---

## 0. Setup
- **TLS 1.3** encrypts app–server traffic. Our own **CA** signs the server
  certificate; the app trusts only `ca.crt` (stops a man-in-the-middle).
  `ca.key` is protected by a passphrase. The certificate is valid for
  `localhost`, `127.0.0.1` and `10.0.2.2` (the laptop, seen from the emulator).
- **`server/.env`** holds the secrets (ignored by Git); `config.py` reads it.
- Two databases: `tripshare` (real) and `tripshare_test` (tests only).

## 1. Engine and models — `data/db.py`, `data/models.py` (§4.11)
- **ORM:** tables as Python classes; values are sent as parameters, so no SQL
  injection.
- **Engine:** one per server, a pool of connections. **Session:** one per
  request; saves changes together on `commit()`.
- Rules in the database itself: `UNIQUE` username/email, `CHECK` username ≥ 3
  characters, random UUID ids (can't be guessed), only hashes stored
  (`password_hash`, `token_hash`), `ON DELETE CASCADE` for sessions.

## 2. Alembic — `alembic.ini`, `migrations/`
- **Version control for the database structure.** Each change to the tables
  is a migration file (`upgrade` / `downgrade`); the database records the last
  one it ran in `alembic_version`.
- Needed because the tables will change many times (verification, trips,
  photos...), without losing data and the same on every computer.
- The DB URL comes from `config.py`, never from `alembic.ini` (no password in Git).
- Commands: `alembic revision --autogenerate -m "..."`, `alembic upgrade head`,
  `alembic current`, `alembic downgrade -1`.

## 3. Repositories — `data/user_repository.py`, `data/session_repository.py` (§3.5)
- The only place that queries a table. Services call them; they never write SQL.
- They never commit: the service commits once, so one request = one transaction.
- `flush()` sends the INSERT now, so a duplicate fails right away
  (`IntegrityError`); `commit()` makes it final.
- Logout sets `revoked = true` (the row is kept).
- Tests use `tripshare_test`, with fresh tables for every test.

## 4. Error codes and frames — `protocol/errors.py`, `protocol/message_parser.py` (§4.2, §4.7)
- **Frame** = 4-byte length + JSON body. Needed because TCP is a byte stream:
  messages can arrive split or joined.
- `readexactly(n)` puts a split frame back together.
- **Security:** the length is checked (≤ 65,536) *before* reading the body, so
  a client can't make the server hold a huge message → 104, connection closed.
- `ErrorCode`: the 38 codes of §4.7. `ApiError(code, message)` carries one to
  the client; the message never contains internal details.

## 5. Requests and responses — `MessageParser.parse_request`, `protocol/message_builder.py` (§4.3)
- `parse_request` checks a frame body, in order:
  - doesn't start with `{`, not UTF-8 or not JSON → **101**
  - `version` other than 1 → **105** (checked first: another version may have
    another structure)
  - a field missing, of the wrong type, or unknown → **102**
- `Request` is a pydantic model: `strict` (no `"1"` → `1`), `extra="forbid"`
  (unknown fields rejected), `frozen` (can't be changed after the check),
  `request_id` must be a UUID.
- Error messages name the field, never its value (it could be a password).
- If the JSON was read, the error keeps the `request_id`, so the app can match
  it to its request; otherwise `request_id` is `null`.
- `MessageBuilder.build_ok` / `build_error` make whole frames:
  `{version, request_id, status, data | error{code, name, message}}`.
  The length counts UTF-8 bytes, not characters.

## 6. Passwords and sessions — `security/password_hasher.py`, `security/session_manager.py` (§3.3)
- Steps 6 and 7 were swapped: the dispatcher's token check needs `SessionManager`.
- **Argon2id** (`hash`, `verify`): slow and memory-heavy on purpose, so guessing
  passwords from a stolen database is very expensive. A random salt per hash:
  the same password gives different hashes. The salt and parameters are stored
  inside the hash string (`$argon2id$...`).
- Hashing takes CPU time, so async code will run it with `asyncio.to_thread`
  (the server keeps serving other clients meanwhile).
- **Token:** `secrets.token_urlsafe(32)` = 256 random bits, sent to the app once.
  Only its **SHA-256** is stored.
- **Why the token hash has no salt (passwords do):** the server finds a
  session by hashing the received token and searching for that hash. A random
  salt would change the hash every time, so the search could never match. A
  salt protects weak, human-chosen passwords from guessing lists; a token is
  256 random bits, so there is nothing to guess.
- `validate_token`: unknown or revoked → **205**, expired (30 days) → **206**,
  otherwise the `user_id`.
## 7. The server — `network/tcp_server.py`, `client_connection.py`, `dispatcher.py`, `main.py` (§3.2)
- **`TcpServer`:** `asyncio.start_server` on 8443 with **TLS 1.3 only**
  (minimum = maximum = 1.3). One task per client runs the loop: read frame →
  parse → dispatch. 101/102/105 keep the connection open; 104 closes it.
- **`ClientConnection`:** one client's reader/writer. `drain()` makes the
  server wait if a client doesn't read, so its memory can't grow.
- **`RequestDispatcher`:** unknown action → 103; every action except REGISTER
  and LOGIN needs a valid token (204/205/206). **One database session per
  request**, committed only if the handler succeeds; any error rolls it back.
  An unexpected error → 107 to the client, the traceback only in the server
  log (never the payload or the token).
- Tests: a real TLS client trusting only `ca.crt`. TLS 1.2 is refused, and a
  client that doesn't trust our CA refuses the server.
- Run: `python main.py` from `server/` (venv active). Ctrl+C stops it.
## 8. The 4 actions — `services/`, `network/routes.py` (§3.4, §4.4)
- **Validation** (106): username 3–30 of `[A-Za-z0-9_.]`, email format
  (≤ 255, one `@`, a dot in the domain, no spaces), password 8–128 with a
  letter and a digit. A missing or non-text field → 102.
- **REGISTER:** email lowercased; duplicates → 202 / 203; Argon2id hash in a
  thread (`asyncio.to_thread`); `display_name = username`. The checks give a
  clear error; the **UNIQUE constraint is the real guard** when two sign ups
  race (the `IntegrityError` becomes 202 / 203).
- **LOGIN:** wrong password and unknown email get the **same 201**. For an
  unknown email the server still runs Argon2 on a dummy hash, so the response
  time doesn't reveal which emails exist.
- **LOGOUT** revokes the session. **GET_MY_PROFILE** returns `data.profile`
  (design §4.4): user fields + `bio`, `profile_photo_id`; counts come with Follows.
- Responses never contain the email or the password hash.
- Handlers (`routes.py`) only read the payload, call a service and build the
  data; the logic is in the services.

## 9. App setup

- **Libraries, pinned exactly:** `flutter_riverpod` 2.6.1 (state),
  `go_router` 17.5.0 (screens), `flutter_secure_storage` 11.2.0 (token),
  `uuid` 4.7.0 (`request_id`). The newer Riverpod 3 / go_router 18 need
  Dart 3.12; we have 3.11.5.
- **`assets/certs/ca.crt`:** a copy of our CA certificate (public, no key).
  The app will trust only this CA, so a fake server can't pretend to be ours.
- **`config.dart`:** server `10.0.2.2:8443` (the emulator's name for the
  laptop); a real phone uses `--dart-define=SERVER_HOST=...`.
- **`theme.dart`:** light, white, blue `#2563EB`, gray outlined fields,
  full-width buttons. The demo counter app was replaced.

## 10. Frame codec (app)

- `ProtocolCodec` (design §3.6): `encodeJson` adds the 4-byte big-endian
  length (bytes, not characters); `decode` turns TCP chunks into whole frames.
- **TCP has no message borders:** a frame can come in pieces, or several in
  one chunk. The decoder keeps a buffer and outputs only complete frames.
- **Same 64 KiB limit as the server**, checked on the length before waiting
  for the body, so a bad server can't make the app collect huge data.
- A frame cut off when the connection closes is dropped.

## 11. API client (app)

- `ApiClient` (design §3.6) opens one `SecureSocket`:
  `SecurityContext(withTrustedRoots: false)` + **only our CA**, minimum TLS
  1.3, and the host name must match the certificate. A server with a
  certificate from any other CA is refused (tested with a throwaway CA).
- `send(action, payload)` adds `version`, a new UUID `request_id` and the
  token, and waits on a `Completer` stored under that `request_id`. Answers
  can come in any order; each goes to its own request.
- Status ERROR → `ApiException(code, name, message)`; the app decides by
  the code. No answer (no server, lost connection, TLS failure, 15 s
  timeout) → `ApiConnectionException`. A lost connection reconnects on the
  next request.
- Checked against the real Python server: wrong LOGIN → 201.

## 12. Login state (app)

- **Token storage:** `SecureTokenStore` uses `flutter_secure_storage`
  (encrypted with an Android Keystore key; other apps can't read it).
- **`AuthController`** (Riverpod `AsyncNotifier<User?>`): loading /
  `null` = logged out / a `User` = logged in / error = no connection at start.
- **At start:** no token → logged out. A token → GET_MY_PROFILE. 204/205/206
  → token deleted, logged out (§5.3). No connection → error + Retry; the
  token is **kept**, since the session may still be valid.
- **Register** = REGISTER then LOGIN (§6.2). Login errors go to the screen;
  the state stays logged out.
- **Logout** forgets the token even offline (it then expires on the server).
- **Providers** (`apiClientProvider`, `tokenStoreProvider`) let tests swap in
  a fake server and an in-memory store.

## 13. Screens + router (app)

- **Router** (`go_router`): `redirectFor(authState, location)` decides the
  page from the login state only: loading/offline → splash, logged out →
  Login/Register only, logged in → home. Without login there is no way to
  the tabs.
- **Login:** one general error ("Wrong email or password", design §5.4).
- **Register:** the server's input rules are copied in the app
  (`validation.dart`), plus "passwords match". This is for comfort; the
  server still checks everything. 202/203 show under the email/username.
- While a request runs, the button shows a spinner and is disabled, so
  nothing is sent twice.

## 14. Tabs + Profile (app)

- **Bottom bar:** Home, Chat, Create, Search, Profile (design §5.1), icons
  only; labels stay as tooltips for screen readers.
- `StatefulShellRoute.indexedStack`: each tab keeps its own pages while
  another tab is open.
- Home, Chat, Create and Search share one "In development" page.
- **Profile:** the display name on top, and Log out. (In the design, Log
  out is in S14 Settings; it moves there when Settings is built.)

## 15. End-to-end

- `README.md` "How to run": server, emulator, app, a real phone later,
  tests, and what to check when something fails.
- Tests: 106 server + 87 app, all passing.
- Emulator check: sign up → tabs → reopen (still logged in) → log out →
  wrong password → duplicate email/username → server stopped. In psql:
  `$argon2id$` hashes, 64-hex token hashes, `revoked` true after logout.