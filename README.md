# TripShare
An Android app for documenting, sharing and discovering trips. Flutter client and Python server over TLS 1.3, with PostgreSQL and encrypted photo storage.

## Folders

| Folder | What is in it |
|---|---|
| `server/` | Python server |
| `app/` | Flutter Android app |
| `certs/` | TLS certificates. Private keys (`.key`) are never committed |
| `docs/` | Project documents. `docs/authentication.md`: progress and explanations for the authentication feature |
| `.vscode/` | VS Code settings and F5 run configurations |

## Activate the venv

From the `tripshare` folder, in PowerShell:

```powershell
server\.venv\Scripts\Activate.ps1
```

## First-time setup

1. Install the server libraries (venv active):

```powershell
pip install -r server\requirements.txt
```

2. Create the CA and server certificate. OpenSSL asks for the CA passphrase:

```powershell
.\certs\make_certs.ps1
```

3. Create the database role and databases (PostgreSQL 19), in `psql` as `postgres`:

```sql
CREATE ROLE tripshare LOGIN PASSWORD 'choose-a-password';
CREATE DATABASE tripshare OWNER tripshare;
CREATE DATABASE tripshare_test OWNER tripshare;
REVOKE CONNECT ON DATABASE postgres FROM PUBLIC;
```

4. Copy `server\.env.example` to `server\.env` and set `DB_PASSWORD`. Then check the connection from the `server` folder:

```powershell
python -m scripts.check_db
```

5. Create the tables (Alembic runs every migration that is not applied yet), from the `server` folder:

```powershell
alembic upgrade head
```

## How to run

Needs the first-time setup above (certificates, database, `server\.env`, `alembic upgrade head`).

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
flutter emulators --launch Medium_Phone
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

- **Sign up:** username, email, password (8-128 characters, with a letter and a digit) and confirm password. After sign up you are logged in.
- **Log in:** email and password.
- **Tabs:** Home, Chat, Create, Search and Profile. All but Profile say "In development".
- **Profile:** your name on top and **Log out**.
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
