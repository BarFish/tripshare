# TripShare decisions added to Design v3

If this file and the Design v3 PDF conflict, this file wins.

## Environment
- Windows. Test on an emulator and a real Android phone. The demo server is my laptop.
- PostgreSQL 19. Database `tripshare`, owned by the role `tripshare`. Integration tests use a separate `tripshare_test` database.
- One private repo. Alembic for database changes. Own local CA, trusted by the app.
- Local CA: ECDSA P-256, CA valid for 3 years (key protected by a passphrase), server certificate valid for 1 year.
  The server certificate names `localhost`, `127.0.0.1` and `10.0.2.2`. The phone's address is added later by reissuing only the server certificate.
- The app connects to `10.0.2.2:8443` by default (the emulator). Another address is given with `--dart-define`.
- English interface.

## Input rules
- Password: 8-128 characters, at least one letter and one digit.
- Username: 3-30 characters: English letters, digits, `_` and `.`
  Case-sensitive and stored as typed: `Bar` and `bar` are different users.
- Email: stored in lowercase, so `Bar@x.com` and `bar@x.com` are the same account.
  Format check only (up to 255 characters, no spaces, one `@`, a dot in the domain), with no library.
  The verification code (below) proves the address is real.
- City data: GeoNames, cities with 15,000+ people.

## Profile protocol (feature 2)
- **GET_MY_PROFILE** returns `{profile, counts, visited_countries}`:
  - `profile`: as before (user fields + `bio` + `profile_photo_id`).
  - `counts`: `{trips, followers, following}`, all 0 until Trips and Follows exist.
  - `visited_countries`: ISO codes (e.g. `"FR"`) of the countries of the user's published trips, for the map. Empty until Trips.
- **UPDATE_PROFILE** `{display_name?, bio?, account_type?}` returns `{profile}`.
  - Only the fields sent change; at least one is needed (else 102). Other fields (username, email) are ignored.
  - `display_name`: 1-50 characters after trimming, on one line (no control characters).
  - `bio`: up to 300 characters after trimming, line breaks allowed. `null`, `""` or only spaces clear it.
  - `account_type`: `"public"` or `"private"`.
  - A broken rule is 106, a wrong JSON type is 102. Every field is checked first, so a bad request changes nothing.
- **CHANGE_PASSWORD** (not in Design v3) `{old_password, new_password}` returns `{}`.
  - The new password follows the sign up rules (else 106). A wrong old password is 201.
  - All the user's *other* sessions are revoked; the session that asked stays logged in.
- **DELETE_ACCOUNT** (design 4.4) `{password}` returns `{}`. A wrong password is 201.
  - The user row is deleted, and `ON DELETE CASCADE` deletes their sessions. The email and username are free again.

## World map (feature 2, not in Design v3)
- A flat map on My Profile: the countries of the user's published trips glow.
- Data: Natural Earth 1:50m Admin 0 Countries v5.1.2 (public domain), turned into `app/assets/map/world.json` by `scripts/build_world_map.py`. It's bundled in the app, so no map server or library is needed.
- Projection: Equal Earth, which is equal-area, so every country keeps its real size.
- Country codes: `ISO_A2_EH` (ISO 3166-1 alpha-2, with France `FR`, Norway `NO`, Kosovo `XK`). The same codes go in `visited_countries`.
  - 3 places have no code (Somaliland, N. Cyprus, Siachen Glacier): drawn as land, never counted.
  - Features with the same code are one country (Australia + 2 small Australian territories).
- "N% of the world" = round(N / 195 x 100), at most 100. 195 = the 193 UN members + Vatican + Palestine.

## App screens (feature 2, beyond Design v3)
- Logged out, the app opens on a **Welcome** page (photos, Get started → Register, Log in → Login). Login and Register open on top of it.
- The nav bar is a floating pill (Home, Chat, Search, Profile), with a separate **+** for Create.
- My Profile (S8) has the tabs Map | Trips | Drafts. **Saved** is not on the profile: it is a row in ☰ Settings and activity (S14).
- These pages open over the whole screen, without the nav bar: Settings and activity, Saved, Change password, Edit Profile (S10), and the full-page map.
- Change password asks for the new password twice, because there is no "forgot password" yet.
- Not built yet, shown as "In development": Share profile, Drafts, Saved, Create.

## Photos
- Optional. One per city in a trip and one per activity, plus trip cover and profile photo.
- City photo: `photo_id` column on TripDestinations, `target_type` = `destination`, linked with UPDATE_DESTINATION.
- A new city or activity photo replaces and deletes the old one.

## Server classes
- RateLimiter, IdempotencyStore and FileReconciler are part of the server (add to diagram 3.1).
- The code uses the class names of design §3.2-3.6 (MessageParser, MessageBuilder, RequestDispatcher, repositories, ApiClient, ProtocolCodec, AuthController...).

## Limits
- Login lock: 5 failures per email or 20 per IP in 15 minutes.
- API connections: 200 total, 10 per IP.
- Image server: 20 concurrent connections; 3 per IP before a ticket is presented.
- Token bucket: 30 / 10 per second.
- IdempotencyStore: 10 minutes / 200.
- File reconciliation: every 24 hours, files older than 1 hour.
- Images: up to 25 million pixels. App cache: 200MB / 160MB / 30 days.

## Email verification (new, not in Design v3)
- After REGISTER, the server emails a 6-digit code. It is sent with Gmail SMTP (Python's `smtplib` over TLS) from a project Gmail account.
- The code is valid for 10 minutes and stored only as a hash. 5 wrong tries cancel it. It can be resent at most once a minute.
- An unverified account cannot log in (new error EMAIL_NOT_VERIFIED). It is deleted after 24 hours, which frees its email and username.
- New actions VERIFY_EMAIL and RESEND_CODE, and a Verify screen. The details are decided when this step starts.

## Build order
There is no fixed plan for all features: when one is done, the next is chosen and planned.
- Feature 1: REGISTER, LOGIN, LOGOUT, GET_MY_PROFILE (done, merged into `main`).
  - Protection now (essentials only): TLS 1.3, Argon2id, hashed session tokens, dummy hash, message size limit.
  - Protection later: login lockout, register limit, token bucket, connection caps, timeouts, IdempotencyStore.
- Feature 2: app design + My Profile (branch `feature/design-and-profile`, progress in `docs/profile.md`).
- Possible later features: email verification (above), forgot password.

## Scope
- Tabs that are not built yet show "In development" (now: Home, Chat, Create, Search, and Drafts on My Profile).
  A button of a feature that isn't built yet (Share profile) shows a short "... is in development" message.
- Log out is in S14 Settings and activity, opened by ☰ on My Profile.
- If behind schedule, simplify only visual polish.
- Extras (search, then likes, then comments) start only after the core passes its tests, never after 7.3.2027.
- Feature freeze: 28.2.2027.
