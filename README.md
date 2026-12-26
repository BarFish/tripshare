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

Server (from the `tripshare` folder):

```powershell
server\.venv\Scripts\Activate.ps1
cd server
python main.py
```

App (second terminal, with an emulator or phone connected):

```powershell
cd app
flutter pub get
flutter run
```

Or in VS Code: open Run and Debug, choose `Server`, `App` or `Server + App`, and press F5.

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
