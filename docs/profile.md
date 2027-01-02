# Building the app design and My Profile

Branch `feature/design-and-profile`.

**Goal:** a real look for the app, from the inspiration images in `docs/design_inspiration/` (only on this computer, not in Git):
- Blue `#1E7BFF` on a pale blue background, the Outfit font, Phosphor icons, pill buttons and fields.
- A Welcome page for logged-out users.
- A floating nav bar.
- An Instagram-style My Profile (design S8) with:
  - Map | Trips | Drafts tabs. The Map is a dark world map where the countries of published trips glow.
  - Edit Profile (S10).
  - Settings and activity (S14, with Saved).

Login and Register keep exactly the same fields; only the look changes.

## Progress

| Step | What | Status |
|---|---|---|
| 0 | Branch, inspiration images, this doc | Done |
| 1 | Design base: font, icons, theme, logo, splash | Done |
| 2 | Login + Register restyle | Done |
| 3 | Welcome page + routes | Done |
| 4 | Floating nav bar + avatar | Done |
| 5 | Server: GET_MY_PROFILE counts + UPDATE_PROFILE | Done |
| 6 | Server: CHANGE_PASSWORD + DELETE_ACCOUNT | Done |
| 7 | App: Profile model + ProfileController | Done |
| 8 | App: world map data (Natural Earth, Equal Earth) | Done |
| 9 | App: map drawing (glow, zoom, names) | Done |
| 10 | App: My Profile screen (Map, Trips, Drafts) + Settings with Log out | Done |
| 11 | App: full-page map with stats | Done |
| 12 | App: Edit Profile | Done |
| 13 | App: the rest of Settings (Saved, private, password, delete, about) | Done |
| 14 | End-to-end on the emulator + README | Done (the emulator check is yours) |

---

## 0. Setup
- New branch from `main`; merged only when you say so.
- `docs/design_inspiration/`: the reference images (screenshots of other apps). They are in `.gitignore`, so they stay only on this computer.

## 1. Design base
- **Outfit font:** 4 TTF files in `app/assets/fonts/` (400, 500, 600, 700), registered in `pubspec.yaml`.
  - Bundled in the app, so no font is downloaded at runtime.
  - SIL Open Font License (`OFL.txt` next to the files).
- **Phosphor icons:** `phosphor_flutter` 2.1.0, pinned (MIT, needs only Flutter).
  - They are ordinary `IconData` constants (e.g. `PhosphorIconsFill.airplaneTilt`).
  - A release build keeps only the icons the app uses.
- **`theme.dart`:**
  - `AppColors`: one place for every color.
  - Fields and buttons are pills.
  - The icon in a field turns blue while you type.
  - Red is used only for errors.
- **`PaleBackground`:** a top-to-bottom pale blue gradient behind the logged-out pages.
- **`TripShareLogo`:** a blue square with an airplane, plus the name. It scales with `size`, and a `FittedBox` shrinks it on a narrow screen instead of overflowing.
- **Splash:** the logo on the pale background. Same behavior as before (spinner, or "Can't reach the server" + Retry).

## 2. Login + Register restyle
- The login_1 layout: pale background, round back button, title on the left with a gray line.
- **`LabeledField`:** the label above the field, an icon inside it, a gray hint.
  - The hints are different from the error messages ("name@example.com", not "Enter your email"), so the two never look alike.
- **`PasswordField`:** a lock icon, dots as the hint, and a Phosphor eye to show/hide.
  - **Security:** no keyboard suggestions in password fields, so the keyboard doesn't learn passwords.
- **The same fields, rules and error handling as before.** Only the look changed.

## 3. Welcome page + routes
- **Welcome** (welcome1, right): 6 tiles in 3 columns that start at different heights, "Share every trip with your friends", **Get started** → Register, **Log in** → Login.
  - Each tile's position is a fraction of the grid's height, so it fits any screen.
  - Below 560 px high (a phone turned sideways) the photos are hidden and the page scrolls.
  - **The original photos** are in `assets/welcome_photos/` at the top of the repo, numbered by their tile (`1_desert.jpg` … `6_thailand.webp`).
  - **The app's copies:** `app/assets/welcome/welcome_1.jpg` … `welcome_6.jpg`, cropped to fill each tile (`BoxFit.cover`).
    - Shrunk with Pillow to at most 800×1000 (3.9 MB → 717 KB) and re-encoded as JPEG.
    - **Security:** re-encoding drops all EXIF metadata, where a phone stores the GPS location. A test checks that no bundled photo has an EXIF block.
- **Routes:** `/welcome`, with `/welcome/login` and `/welcome/register` under it.
  - Opening Login puts it *on top of* Welcome, so the round back button and Android's back gesture both return to Welcome.
  - `redirectFor`: logged out → only these 3 pages; logged in → never back to them.
  - **Security:** the redirect is still the only gate; a logged-out user can't reach a tab by typing its address.

## 4. Floating nav bar + avatar
- **`FloatingNavBar`:** a dark navy pill with Home, Chat, Search and Profile, plus a separate round blue **+** for Create.
  - The open tab is a white pill with a filled icon and its name; the others are icons only.
  - On a very narrow phone the open tab shows only its icon, so nothing overflows.
  - `extendBody: true`: the page goes on under the bar, and each page's `SafeArea` keeps its content above it.
- **`Avatar`:** a blue circle with the first letter of the name (on the Profile tab). Photos replace it in their own feature.
  - `characters` takes the first *visible* letter, so an emoji or an accented letter isn't cut in half.
- **In development page:** a pale blue circle with a hammer, "In development", and a gray line.
- Same routes and tab logic as before: each tab keeps its page; tapping the open tab again returns to its first page.

## 5. Server: GET_MY_PROFILE counts + UPDATE_PROFILE
- **GET_MY_PROFILE** now also returns `counts` (trips, followers, following) and `visited_countries` (ISO codes for the map).
  - `UserService.get_counts` and `get_visited_countries` return 0 and `[]`; each line notes which feature fills it in.
- **UPDATE_PROFILE** changes only the fields sent (`display_name`, `bio`, `account_type`). The rules are in `decisions.md`, "Profile protocol".
  - The handler copies only those 3 names from the payload, so a request can't change `username`, `email` or anything else.
  - **Security:** all values are checked before any is changed, and the dispatcher commits only if the handler succeeds, so a bad request changes nothing.
  - **Security:** no control characters in a display name (no hidden characters or line breaks in a name other users will see).
- Tests: the `server` and `client` fixtures moved to `conftest.py`, so every test file can use them. 28 new tests in `test_profile.py`.

## 6. Server: CHANGE_PASSWORD + DELETE_ACCOUNT
- Both are in `AuthService` and both ask for the password again (`_check_password`; wrong → 201).
  - **Security:** a valid token isn't enough: someone with a stolen token, or an unlocked phone, can't change the password or delete the account.
- **CHANGE_PASSWORD:** the new password follows the sign up rules (106), is hashed with Argon2id, and all *other* sessions are revoked in one UPDATE (`SessionRepository.revoke_others`).
  - **Security:** after a password change, a thief's token stops working, while the phone that asked stays logged in.
- **DELETE_ACCOUNT:** deletes the user row; `ON DELETE CASCADE` deletes the sessions, so every token of the account gets 205.
- Tests: 18 new in `test_account.py` (other sessions revoked, nothing changes on an error, session rows deleted, the email can sign up again).

## 7. App: Profile model + ProfileController
- **`models/profile.dart`:** the whole GET_MY_PROFILE answer: `user`, `bio`, `profilePhotoId`, `counts` and `visitedCountries`.
  - `visitedCountries` is a Set, so a country is counted only once.
  - `worldPercent` = round(N / 195 × 100), at most 100.
  - **Security:** a missing field or a wrong type is a `FormatException`, so a bad answer never becomes a half-filled profile.
  - `withProfileJson` is used after UPDATE_PROFILE, which sends only `profile`: the counts and the countries are kept.
- **`controllers/profile_controller.dart`** (design §3.6) has `loadProfile` (Retry), `updateProfile` (name + bio) and `setAccountType`.
  - It loads the profile again only when the logged-in *user* changes, not on every name change.
  - After a change, the new user goes to `AuthController.userChanged`, so the nav avatar shows the new letter.
  - Errors are thrown to the screen, and the profile stays as it was.
  - **Security:** a 204/205/206 answer (e.g. the password was changed on another phone) calls `AuthController.sessionEnded`: the token is deleted and the app goes to Welcome (design §5.3).
  - A build counter drops an answer that arrives after another user logged in, so one user never sees another's profile.
- `user.dart`: `account_type` is `"public"` / `"private"`, as the server stores it (the old comment said upper case).
- Tests: 40 new (`profile_test.dart`, `profile_controller_test.dart`, and 3 in `auth_controller_test.dart`).

## 8. App: world map data
- **`scripts/build_world_map.py`** (Python standard library only, run once by hand) turns Natural Earth's 242 features into `app/assets/map/world.json`: 240 countries, about 41,700 points, 614 KB.
  - Douglas-Peucker simplification (0.03 degrees, about 3 km) and coordinates rounded to 3 decimals (about 100 m).
  - A ring too small to stay a ring is dropped, except a country's largest one, so even the Vatican keeps a shape.
  - **Security:** the downloaded file is only read as data. The script runs no code from it and doesn't download anything itself.
- **`lib/map/equal_earth.dart`:** the Equal Earth formula, lon/lat -> a point on the map (y down, as on the screen).
- **`lib/map/world_map_data.dart`:** reads the file once (`worldMapProvider`) and builds one `Path` per country. Even-odd fill makes inner rings holes (Lesotho in South Africa).
  - **Security:** a bad file is a `FormatException`, never a half-drawn map.
- Tests:
  - 32 new app tests: the formula's edges, and that areas keep their true size everywhere. The real file: at most 1 MB, about 240 countries, each code once, the tiny countries present, every name inside its country, Lesotho as a hole.
  - 16 script tests in `scripts/test_build_world_map.py`.

## 9. App: map drawing (glow, zoom, names)
- **`lib/map/world_map_painter.dart`** draws, in order: the ocean, all the land as one path, the visited countries (a blurred blue glow, then the blue fill), the borders, and the names.
  - `fitMatrix` fits the whole map in the box, centered (like `BoxFit.contain`).
  - The glow, the borders (0.5 px) and the names (11 px, white at 70%) keep the same size in pixels at every zoom.
  - `placeLabels`: names appear only from 2.5x, only where the name fits inside the country's main shape (mainland France, not French Guiana), only fully on the screen, and never overlapping (the bigger country wins).
  - `MapLabelCache` lays out each name once, because the map is painted again on every zoom step.
- **`lib/map/world_map_view.dart`:** the profile card (the whole map, no gestures) or the full-page map (pinch 1x-8x, drag). It loads the map through `worldMapProvider`: only the dark ocean while loading, and "Map not available" if the file is broken.
  - InteractiveViewer only handles the fingers (its child is empty). The painter draws with the InteractiveViewer's matrix itself, which keeps the sizes above fixed.
  - A screen reader hears "World map, N countries visited".
- Tests: 25 new, with a fake 4-country world:
  - exactly which calls are painted, in order (the `paints` matcher);
  - which names appear at each zoom;
  - a real two-finger pinch, and that it stops at exactly 8x;
  - the loading and error states;
  - the real `world.json` drawn with France lit.

## 10. App: My Profile screen
- **`ProfileScreen`:**
  - The top bar: "@username" (with a lock if the account is private) and ☰.
  - The avatar, the name and the 3 counts ("1 Trip", "2 Trips"); the bio; **Edit profile** and **Share profile**.
  - Then the Map | Trips | Drafts tabs.
  - The top bar comes from AuthController, so it shows at once. The rest waits for GET_MY_PROFILE: a spinner, or "Couldn't load your profile" + Retry (design §5.3).
  - One scrolling page (`CustomScrollView`): the header, the tab bar, and only the open tab's part.
- **Map tab** (open first): a dark rounded card in the map's own shape, with the whole world (no gestures). Under it, `MapStats`: "N Countries" and "N% of the world".
- **Trips tab:** "No trips yet" and **Create a trip**, which opens the Create tab.
- **Drafts tab:** In development.
- **Share profile:** a short "Share profile is in development" message at the bottom.
- **Settings and activity** (☰): a full-screen page, with no nav bar.
  - It is `/profile/settings` on the router's root navigator, above the tabs.
  - For now it has only **Log out** (a spinner while it's sent, so a 2nd tap does nothing). Step 13 adds the other rows.
  - **Security:** the redirect still guards it; logged out, `/profile/settings` goes to Welcome.
- Shared widgets:
  - `EmptyState` (§5.3), which the In development page now uses too.
  - `Stat` and `MapStats`.
  - The Phosphor back arrow in the theme, for every page opened on top.
- Tests: 22 new (`profile_screen_test.dart`, `settings_screen_test.dart`, the router). The 3 Log out tests moved out of `home_shell_test.dart`.

## 11. App: full-page map
- Tapping the map card (an "expand" icon in its corner) opens **`MapScreen`** at `/profile/map`, over the whole screen like Settings.
  - The dark map fills the page above a white sheet with "N Countries" and "N% of the world". A round back button sits on top.
  - Pinch 1x-8x and drag; the names appear from 2.5x (step 9).
  - The status bar icons turn light on the dark page.
- **`keepMapOnScreen`** (in `world_map_painter.dart`) fixes the pan after every zoom or drag step, so no empty ocean shows beside the map:
  - on an axis where the zoomed map is bigger than the screen, it must cover the whole screen;
  - where it is smaller (the height, on a tall phone at 1x-2x), it is centered.
  - It never changes the zoom. A pure function, so it is tested without a screen.
- Tests: 11 new. A real drag 3000 px past each edge keeps the map covering the box; without the fix the test fails (10.6 px of empty ocean).

## 12. App: Edit Profile
- **`EditProfileScreen`** at `/profile/edit` (from **Edit profile**), over the whole screen: the avatar, **Name**, **Bio** (3-6 lines, with a "12 / 300" counter), and **Save**.
  - `validateDisplayName` / `validateBio` in `validation.dart`: the server's rules (1-50 and up to 300 characters after trimming, no control characters in a name), counted in code points like Python's `len()`, so an emoji counts as the server counts it.
  - Save sends the trimmed name and bio (an empty bio clears it), with a spinner, and can't be sent twice. If nothing changed, nothing is sent.
  - On success: "Profile saved", back to My Profile, and the nav bar letter changes (`userChanged`).
  - Errors: the server's 106 goes under its field (the message starts with the field's name); offline or anything else goes above Save, and the page keeps what was typed.
- **Router fix:** the redirect now runs again only when the *login status* changes (`loginStatus`: waiting / logged in), not on a new name.
  - Before, the name change re-ran the redirect, which rebuilt the page stack and re-opened Edit Profile right after Save closed it. An Edit Profile test found it.
  - **Security:** the gate is the same; the redirect still runs on every login, logout and session end.
- Tests: 16 new (Edit Profile, the 2 rules, `loginStatus`).

## 13. App: Settings and activity
- The rows, in groups:
  - **Your activity:** **Saved** opens a Saved page (In development until Trips).
  - **Account:** **Private account** and **Change password**.
  - **About:** **About TripShare** (version 1.0.0).
  - Then **Log out** and a red **Delete account**.
- **Private account** switch:
  - It moves at once, and is disabled while UPDATE_PROFILE is sent.
  - On an error it goes back, with the reason at the bottom.
  - On success the profile and the top bar lock follow (`setAccountType` → `userChanged`).
- **Change password** (`/profile/settings/password`): the current password, the new one, and the new one again.
  - The repeat field is there because there is no "forgot password" yet: a typo in the new password would lock the user out.
  - Errors: 201 goes under the current password ("Wrong password"), 106 under the new one.
  - The page says that this phone stays logged in and every other phone is logged out.
- **Delete account:** a dialog asks for the password.
  - `AuthController.deleteAccount` sends DELETE_ACCOUNT, then forgets the token. The router replaces every page, the dialog included, with Welcome.
  - A wrong password (201) shows under the field, and nothing is deleted.
- `AuthController.changePassword` / `deleteAccount`: a 204/205/206 logs out here too, like ProfileController.
- **Security:** both ask for the password again (design §4.4). The password fields never get keyboard suggestions and are never logged.
- **About:** the version (`AppConfig.version`, checked against `pubspec.yaml` by a test) and the credits.
  - **View licenses** lists every package's license, and the Outfit font's OFL (`registerLicenses` in `main.dart`). The OFL asks to be shipped with the font.
- The theme makes dialogs white with an Outfit title, instead of Material's lavender tint.
- Tests: 25 new (Settings, Change password, `AuthController`).

## 14. Wrap-up
- **README:**
  - what the app does now;
  - a **Credits** table: Natural Earth (public domain), Outfit (OFL), Phosphor (MIT);
  - how to rebuild the map file.
  - The download (`*.geojson`) is in `.gitignore`.
- **decisions.md:** "App screens (feature 2)": Welcome, the nav bar, Saved in the menu, the full-screen pages, the repeated new password.
- A debug APK builds (`flutter build apk --debug`).
- Totals: 279 app tests, 152 server tests, 16 script tests.
- **To check on the emulator** (server running with `python main.py`):
  1. Logged out: Welcome → Get started, back, Log in.
  2. The floating bar: + opens Create, and the Profile tab shows your first letter.
  3. Profile:
     - the Map tab shows "0 Countries" and "0% of the world";
     - Trips shows "No trips yet", and Create a trip opens Create;
     - Drafts says In development.
  4. Full map:
     - tap the map: the full page opens;
     - pinch: the names appear;
     - drag: it stops at the map's edges;
     - the back button returns.
  5. Edit profile: change the name and the bio, then Save.
     - Both are still there after restarting the app.
     - The nav bar letter changes.
  6. ☰ Settings:
     - Saved says In development;
     - Private account: the lock appears next to @username;
     - Change password: a wrong current password fails; after a change, the new password works at the next login and the old one doesn't.
  7. Delete account → Welcome; the same email can sign up again.
