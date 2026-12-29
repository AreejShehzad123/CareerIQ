# CareerIQ setup (Windows PowerShell)

## 0. What you need installed
- Python 3.11+ (`python --version`)
- Flutter SDK with Chrome and Android Studio (`flutter doctor` should be green for Chrome and Android)
- A free MongoDB Atlas account (no local MongoDB install needed)

## 1. MongoDB Atlas (one time)
1. Create a free **M0** cluster at https://cloud.mongodb.com.
2. **Database Access** -> add a database user (username + password). Prefer letters and digits in the password;
   special characters must be URL-encoded inside the connection string.
3. **Network Access** -> add your current IP (for quick development you may allow `0.0.0.0/0`, then tighten it).
4. **Connect -> Drivers** -> copy the connection string, replace `<password>`.

## 2. Backend
```powershell
cd careeriq\backend
python -m venv .venv
.\.venv\Scripts\Activate.ps1        # if blocked: Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
pip install -r requirements.txt
Copy-Item .env.example .env
notepad .env                         # set MONGO_URI and JWT_SECRET (see comments inside)
python -c "import secrets; print(secrets.token_urlsafe(64))"   # paste the output as JWT_SECRET
flask --app wsgi seed                # creates indexes and loads careers, skills, question banks
python wsgi.py                       # API on http://localhost:5000
```
Check it: open http://localhost:5000/api/health (should show `"database":"up"`) and
http://localhost:5000/api/catalog/careers.

Run the tests (they use an in-memory database, so no Atlas needed):
```powershell
python -m pytest -q
```

## 3. Frontend (one time, then run)
```powershell
cd careeriq
.\scripts\setup-frontend.ps1         # generates android/ and web/, installs packages
```

### Web (Chrome)
Keep the backend running in the first window. In a second PowerShell window:
```powershell
cd careeriq\frontend
flutter run -d chrome --web-port 8080
```
The port matters: the backend only accepts browser requests from the origins in `CORS_ORIGINS`.

### Android emulator
Start an emulator in Android Studio (Device Manager), then:
```powershell
cd careeriq\frontend
flutter devices
flutter run -d <emulator-id>
```
The emulator reaches your PC at `10.0.2.2`, which the app uses automatically.

### Real Android phone (same Wi-Fi as the PC)
```powershell
ipconfig                             # note your IPv4 address, e.g. 192.168.1.20
cd careeriq\backend; python wsgi.py  # already listens on all interfaces
cd ..\frontend
flutter run -d <phone-id> --dart-define=API_BASE_URL=http://192.168.1.20:5000
```
Allow Python through Windows Firewall when prompted.

## Security notes
- `.env` holds secrets and is git-ignored. Only `.env.example` is committed.
- The Flutter app contains no API keys. The optional AI key is read by the backend only.
- Android cleartext (http) is enabled for local development only. Use HTTPS in production.

## Creating an admin account (optional)
The signup page can only create student accounts. To create the first admin, from
the backend folder with the venv active:
```powershell
flask --app wsgi create-admin
```
It will prompt for email, name and a password.

## Password reset emails
Without email settings the reset link is printed in the backend window. Copy it into Chrome.
To send real emails, fill in `backend/.env` and restart the backend. For Gmail:
```
SMTP_HOST=smtp.gmail.com
SMTP_PORT=587
SMTP_USER=your.address@gmail.com
SMTP_PASSWORD=your app password (Google account -> Security -> App passwords)
MAIL_FROM=CareerIQ <your.address@gmail.com>
```
`FRONTEND_URL` must be the address where students open the app, because links start with it.

## Optional AI (Career Coach and interview feedback)
Set `OPENAI_API_KEY` in `backend/.env` and restart. This costs money per use. `OPENAI_MODEL` and
`OPENAI_BASE_URL` allow another model or a compatible service. The coach's messages and the
interview answers are then sent to that service, without name or email. Leave the key empty and
both work with their built-in rules.

## Updating an existing database
Old market names are repaired and saved rankings are calculated again when they are next opened.
The other catalogs are filled only once, so run these from the backend folder after the seed files change.
Each one saves a backup in `backend/backups/` first:
```powershell
python scripts/update_catalog.py      # certifications, events, internships, scholarships; deletes nothing
python scripts/update_study_data.py   # scholarship deadlines, university details; removes exact copies
python scripts/reset_mentors.py       # mentors; REMOVES mentors that are not in seeds/mentors.json
```
