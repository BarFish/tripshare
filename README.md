# TripShare
An Android app for documenting, sharing and discovering trips. Flutter client and Python server over TLS 1.3, with PostgreSQL and encrypted photo storage.

## Folders

| Folder | What is in it |
|---|---|
| `server/` | Python server |
| `app/` | Flutter Android app |
| `certs/` | TLS certificates. Private keys (`.key`) are never committed |
| `docs/` | Project documents. `docs/authentication.md` and `docs/profile.md`: progress and explanations for each feature |
| `scripts/` | `build_world_map.py`: makes the app's world map file (see **Credits**) |
| `assets/welcome_photos/` | The original Welcome photos (the app has shrunk copies without EXIF) |
| `.vscode/` | VS Code settings and F5 run configurations |

## Set up on a new computer

Git holds the code, the docs and the public certificates. These are **not** in Git and must be set up on each computer: the private keys (`certs/ca.key`, `certs/server.key`), `server\.env` (the database password), the Python venv and the databases.

### 1. Install the tools

| Tool | Version used | Notes |
|---|---|---|
| Git | any | |
| Python | 3.11 | Tick "Add python.exe to PATH" |
| PostgreSQL | 19 | Remember the `postgres` password you choose. `psql` is in `C:\Program Files\PostgreSQL\19\bin` |
| Flutter | 3.41.9 (Dart 3.11.5) | The app's library versions are chosen for this version. Check with `flutter --version` |
| Android Studio | any | Installs the Android SDK. Create an emulator in Device Manager, then run `flutter doctor` until Android shows no errors |
| OpenSSL | any | Only to create certificates (step 3, option B). Must be on the PATH: `openssl version` should work in PowerShell. Git for Windows has one in `C:\Program Files\Git\usr\bin` |
| VS Code | any | Extensions: Python, Flutter |

### 2. Clone the repo and open the branch you work on

```powershell
git clone https://github.com/BarFish/tripshare.git
cd tripshare
git switch feature/design-and-profile    # a clone starts on main
```

### 3. Certificates

**Option A (recommended): copy the keys from the old computer.** Copy `certs\ca.key` and `certs\server.key` from the old computer into `certs\` on the new one, with a USB drive or private storage. **Never through Git or GitHub.** (`ca.key` is protected by the CA passphrase.) Nothing else changes: the certificates in Git match these keys.

**Option B: no access to the old computer.** Create a new CA and server certificate. OpenSSL asks you to choose a CA passphrase:

```powershell
.\certs\make_certs.ps1
Copy-Item certs\ca.crt app\assets\certs\ca.crt   # the app must trust the new CA
```

Then commit `certs/ca.crt`, `certs/server.crt` and `app/assets/certs/ca.crt`. The other computer then needs the new `ca.key` and `server.key` (option A), or the app there won't trust its server.

The server certificate is valid for 1 year. To renew it, run `.\certs\make_certs.ps1` on one computer (it keeps the CA), commit `certs/server.crt`, and copy the new `certs/server.key` to the other computer.

### 4. Python venv and server libraries

From the `tripshare` folder:

```powershell
py -3.11 -m venv server\.venv
server\.venv\Scripts\Activate.ps1
pip install -r server\requirements.txt
```

If PowerShell refuses to run `Activate.ps1`, run this once: `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned`.

Activate the venv (the second line) in every new terminal before running the server or `pytest`.

### 5. Database

In `psql` as `postgres` (`& "C:\Program Files\PostgreSQL\19\bin\psql.exe" -U postgres`):

```sql
CREATE ROLE tripshare LOGIN PASSWORD 'choose-a-password';
CREATE DATABASE tripshare OWNER tripshare;
CREATE DATABASE tripshare_test OWNER tripshare;
REVOKE CONNECT ON DATABASE postgres FROM PUBLIC;
```

Copy `server\.env.example` to `server\.env` and set `DB_PASSWORD` to the password above. Then, from the `server` folder (venv active):

```powershell
python -m scripts.check_db    # checks the connection
alembic upgrade head          # creates the tables (runs every migration not applied yet)
```

The new database starts empty: accounts made on the other computer are not copied.

### 6. App libraries

```powershell
cd app
flutter pub get
```

### 7. Check that everything works

```powershell
# Server (venv active, from the server folder)
pytest

# App (from the app folder)
flutter analyze
flutter test
```

All tests should pass. Then follow **How to run** below.

### 8. Continue building

- `CLAUDE.md`: how we work and the fixed rules. Claude Code reads it automatically.
- `docs/decisions.md`: decisions added to the design (wins over the PDF).
- `docs/authentication.md`, `docs/profile.md`: what is built so far, with short explanations.
- Work on a feature branch (see **Git: branches**). `git pull` before you start, `git push` when you stop, so both computers stay in step.

## How to run

Needs the setup above (certificates, venv, database, `server\.env`, `alembic upgrade head`).

### 1. Start the server

From the `tripshare` folder:

```powershell
server\.venv\Scripts\Activate.ps1
cd server
python main.py
```

It prints `API server listening on 127.0.0.1:8443 (TLS 1.3)`. Leave this terminal open; `Ctrl+C` stops the server.

### 2. Start the emulator

In a second terminal:

```powershell
flutter emulators                         # lists the emulators and their ids
flutter emulators --launch Medium_Phone   # the id from the list
```

Or start it from Android Studio's Device Manager. Wait until the Android home screen shows.

### 3. Run the app

```powershell
cd app
flutter pub get
flutter run
```

The first build takes a few minutes. While it runs, press `r` in the terminal to reload after a code change, or `q` to quit.

Or in VS Code: open Run and Debug, choose `Server`, `App` or `Server + App`, and press F5.

### What you can do in the app

- **Welcome:** the photos, **Get started** (sign up) and **Log in**.
- **Sign up:** username, email, password (8-128 characters, with a letter and a digit) and confirm password. After sign up you are logged in.
- **Log in:** email and password.
- **Tabs:** the floating bar with Home, Chat, Search and Profile, and the **+** (Create). All but Profile say "In development".
- **My Profile:** @username (a lock if private), your name, the counts, the bio, and the tabs Map | Trips | Drafts.
  - **Map:** the dark world map; the countries of your published trips glow (none until Trips exist). Tap it for the full-page map: pinch to zoom, names from 2.5x.
  - **Edit profile:** name and bio.
  - **☰ Settings and activity:** Saved (in development), Private account, Change password, About, **Log out**, Delete account.
- The app remembers the login: closing and reopening it keeps you logged in until you log out (the session lasts 30 days).

### The address the app connects to

The app connects to `10.0.2.2:8443`, which inside the emulator means the laptop's `127.0.0.1`. The server certificate is valid for `localhost`, `127.0.0.1` and `10.0.2.2`.

For a real phone later (same Wi-Fi as the laptop):

1. Add the laptop's IP to `[alt_names]` in `certs/openssl.cnf` and run `.\certs\make_certs.ps1` again.
2. Set `HOST=0.0.0.0` in `server\.env`, so the server accepts connections from other devices.
3. Run the app with the laptop's IP:

```powershell
flutter run --dart-define=SERVER_HOST=192.168.1.20
```

### Run the tests

```powershell
# Server (venv active, from the server folder). Uses the tripshare_test database.
pytest

# App (from the app folder)
flutter analyze
flutter test
```

### If something doesn't work

| The app shows | Check |
|---|---|
| "Can't reach the server" | The server is running (step 1), and the app uses `10.0.2.2` on the emulator |
| "Secure connection failed" | `app/assets/certs/ca.crt` is the same file as `certs/ca.crt`. After `make_certs.ps1` creates a new CA, copy it again |
| "Internal server error" | PostgreSQL is running, `server\.env` has `DB_PASSWORD`, and `alembic upgrade head` was run. The server terminal shows the error |
| (the server stops at start) | `certs/server.crt` and `certs/server.key` exist (made by `make_certs.ps1`) |

## Credits

| What | Where | License |
|---|---|---|
| World map: Natural Earth 1:50m Admin 0 Countries v5.1.2 | `app/assets/map/world.json` | Public domain |
| Outfit font | `app/assets/fonts/` | SIL Open Font License 1.1 (`app/assets/fonts/OFL.txt`, also in the app: About > View licenses) |
| Phosphor icons | the `phosphor_flutter` package | MIT |

The Welcome photos in `assets/welcome_photos/` were chosen by the project author.

To rebuild the map file (only if the source or the simplification changes), from the `tripshare` folder:

```powershell
curl.exe -L -o ne_50m_admin_0_countries.geojson https://raw.githubusercontent.com/nvkelso/natural-earth-vector/v5.1.2/geojson/ne_50m_admin_0_countries.geojson
python scripts/build_world_map.py ne_50m_admin_0_countries.geojson
python -m pytest scripts    # the script's tests
```

The downloaded file is not committed; only `world.json` is.

## Git: daily use

```powershell
git pull                          # get the latest version
git status                        # see what changed
git diff                          # see the changed lines
git add .                         # stage all changes
git commit -m "Add login screen"  # save them locally
git push                          # upload to GitHub
```

- Check `git status` before committing. `.venv`, `.env` and `.key` files must not appear.
- Commit after each small step that works.
- Write what the commit does: "Add message parser", not "changes".
- "LF will be replaced by CRLF" is only a warning about Windows line endings.

## Git: branches

A branch lets you build a feature without breaking `main`.

1. Start from an updated `main`:

```powershell
git switch main
git pull
```

2. Create a branch and move to it:

```powershell
git switch -c feature/login
```

3. Work and commit as usual. The first push of a new branch is:

```powershell
git push -u origin feature/login
```

Later pushes are just `git push`.

4. When the feature works, merge it into `main`:

```powershell
git switch main
git pull
git merge feature/login
git push
```

5. Delete the finished branch:

```powershell
git branch -d feature/login
git push origin --delete feature/login
```

Useful commands:

```powershell
git branch              # list branches; * marks the current one
git switch main         # change branch (commit your work first)
git log --oneline       # commit history
```

### Merge conflicts

If both branches changed the same lines, Git reports a conflict.

1. Open the marked files in VS Code.
2. Choose which lines to keep and remove the `<<<<<<<`, `=======` and `>>>>>>>` markers.
3. Test, then finish:

```powershell
git add .
git commit
```

To cancel the merge instead: `git merge --abort`.
