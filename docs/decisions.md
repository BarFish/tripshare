# TripShare decisions added to Design v3

If this file and the Design v3 PDF conflict, this file wins.

## Environment
- Windows. Test on an emulator and a real Android phone. The demo server is my laptop.
- One private repo. Alembic for database changes. Own local CA, trusted by the app.
- English interface.

## Input rules
- Password: 8-128 characters, at least one letter and one digit.
- Username: 3-30 characters: English letters, digits, `_` and `.`
- City data: GeoNames, cities with 15,000+ people.

## Photos
- Optional. One per city in a trip and one per activity, plus trip cover and profile photo.
- City photo: `photo_id` column on TripDestinations, `target_type` = `destination`, linked with UPDATE_DESTINATION.
- A new city or activity photo replaces and deletes the old one.

## Server classes
- RateLimiter, IdempotencyStore and FileReconciler are part of the server (add to diagram 3.1).

## Limits
- Login lock: 5 failures per email or 20 per IP in 15 minutes.
- API connections: 200 total, 10 per IP.
- Image server: 20 concurrent connections; 3 per IP before a ticket is presented.
- Token bucket: 30 / 10 per second.
- IdempotencyStore: 10 minutes / 200.
- File reconciliation: every 24 hours, files older than 1 hour.
- Images: up to 25 million pixels. App cache: 200MB / 160MB / 30 days.

## Scope
- Chat and Search tabs show "Coming soon".
- If behind schedule, simplify only visual polish.
- Extras (search, then likes, then comments) start only after the core passes its tests, never after 7.3.2027.
- Feature freeze: 28.2.2027.
