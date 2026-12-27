# Building the app design and My Profile

Branch `feature/design-and-profile`.

**Goal:** a real look for the app, from the images in `docs/design_inspiration/`:
- Blue `#1E7BFF` on a pale blue background, the Outfit font, Phosphor icons, pill buttons and fields.
- A Welcome page for logged-out users.
- A floating nav bar.
- An Instagram-style My Profile (design S8): Edit Profile (S10), Settings (S14), and visited countries as flag circles.

Login and Register keep exactly the same fields; only the look changes.

## Progress

| Step | What | Status |
|---|---|---|
| 0 | Branch, inspiration images, this doc | Done |
| 1 | Design base: font, icons, theme, logo, splash | |
| 2 | Login + Register restyle | |
| 3 | Welcome page + routes | |
| 4 | Floating nav bar + avatar | |
| 5 | Server: Countries + UserCountries tables | |
| 6 | Server: GET_MY_PROFILE counts + UPDATE_PROFILE | |
| 7 | Server: countries actions | |
| 8 | Server: CHANGE_PASSWORD + DELETE_ACCOUNT | |
| 9 | App: Profile and Country models + ProfileController | |
| 10 | App: My Profile screen | |
| 11 | App: Edit Profile screen | |
| 12 | App: Settings (private, password, delete, about, log out) | |
| 13 | App: flags, countries row, country picker | |
| 14 | End-to-end on the emulator + README | |

---

## 0. Setup
- New branch from `main`; merged only when you say so.
- `docs/design_inspiration/`: the 6 reference images, now in Git, so they reach every computer.
