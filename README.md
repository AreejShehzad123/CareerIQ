# CareerIQ — Career Recommendation & Skills Gap Analysis System

**BSCS Final Year Project** by Ayesha & Areej
Full-stack career guidance platform for Pakistani students.

---

## ✨ Key Features

### Core (Phases 1-10)
- 🔐 **Secure Authentication** — Argon2id + JWT access/refresh tokens
- 📊 **Three Assessments** — Personality (MBTI-inspired), Skills, Interests (RIASEC)
- 🎯 **Explainable Recommendations** — Weighted ranking (Skills 40 · Pers 25 · Int 25 · Interview 10) across 59 careers
- 📈 **Skill Gap Analysis + Roadmaps** — per-career gap breakdown with trackable learning steps
- 🎤 **Voice Mock Interview** — Web Speech API with delivery + content scoring
- 📄 **PDF Report Generation** — 8-section personal career report (reportlab)
- 🔢 **Numerology Reflection Module** — Life Path, Destiny, Soul Urge + Personality numbers (isolated from recommender)
- 🛡️ **Admin Panel** — platform stats, user management, add / edit / delete careers with a form
- 🏅 **Certificates** — PDF certificates that anyone can check at `/#/verify/<ID>`
- 💬 **Career Coach** — prepared answers, or real AI when an API key is set in `.env`
- 🔒 **Hardening** — rate limiting, security headers, cascade delete, @admin_required

### 🌟 NEW — Explorer Modules (Phases 11-13)
- 🎓 **Scholarships Explorer** — 25 Pakistani + international scholarships with filter by level, country, funding
- 🏛️ **University Finder** — 30+ Pakistani universities with program mapping, fee ranges, admission tests
- 📈 **Market Insights** — Estimated salary ranges (PKR, fixed data), demand level, YoY growth, top employers, in-demand skills

### 🎨 Aurora UI (Phase A)
- Dark navy canvas with electric violet/cyan/pink gradient orbs
- Full marketing landing page with animated hero + feature grid
- Glassmorphism cards + gradient buttons with hover glow
- Smooth page transitions and scroll-reveal animations
- Linear/Vercel-inspired aesthetic

---

## 🛠️ Tech Stack

- **Frontend:** Flutter 3.x (web + Android) · Riverpod · go_router · Dio · flutter_animate · Lottie
- **Backend:** Flask 3.x · pydantic · PyMongo · Argon2 · JWT · Flask-Limiter
- **Database:** MongoDB Atlas (cloud)
- **Testing:** pytest (475 tests, in-memory mongomock)
- **PDF:** reportlab
- **Voice:** Web Speech API (browser-side)

---

## 📁 Project Structure

```
careeriq/
├── backend/                     # Flask API
│   ├── app/
│   │   ├── routes/              # All HTTP endpoints
│   │   ├── admin/               # Admin service layer
│   │   ├── assessments/         # Assessment scoring
│   │   ├── auth/                # Argon2 + JWT
│   │   ├── routes/numerology.py # Numerology calculations (isolated)
│   │   ├── interviews/          # Voice scoring
│   │   ├── reports/             # PDF builder
│   │   ├── recommendations/     # Weighted recommender
│   │   ├── roadmaps/            # Gap + roadmap
│   │   ├── profile/             # User profile
│   │   ├── db/                  # Indexes + seed
│   │   ├── services/            # Password, token
│   │   └── utils/               # Errors, helpers
│   ├── seeds/                   # JSON seed data
│   │   ├── careers.json
│   │   ├── skills.json
│   │   ├── personality_questions.json
│   │   ├── interest_questions.json
│   │   ├── interview_questions.json
│   │   ├── scholarships.json    # NEW (25 entries)
│   │   ├── universities.json    # NEW (30 entries)
│   │   └── market_insights.json # NEW (10 careers)
│   ├── tests/                   # pytest suite (475 tests)
│   ├── requirements.txt
│   ├── .env.example
│   └── wsgi.py
│
├── frontend/                    # Flutter app
│   ├── lib/
│   │   ├── core/
│   │   │   ├── theme/           # Aurora dark theme + gradients
│   │   │   ├── router/          # go_router with guards
│   │   │   ├── network/         # Dio client + API exceptions
│   │   │   ├── layout/          # Responsive shell + sidebar
│   │   │   └── config/          # Environment
│   │   ├── shared/widgets/      # NEW Gradient + Glass components
│   │   └── features/
│   │       ├── landing/         # NEW Marketing landing page
│   │       ├── auth/            # Login + signup + reset
│   │       ├── dashboard/       # Personal dashboard (rewritten)
│   │       ├── assessments/     # 3 assessment flows
│   │       ├── recommendations/ # Career matches
│   │       ├── roadmaps/        # Gaps + roadmap
│   │       ├── interviews/      # Mock interview
│   │       ├── reports/         # PDF reports
│   │       ├── numerology/      # Life path + destiny numbers
│   │       ├── admin/           # Admin panel
│   │       ├── profile/         # Profile + settings
│   │       ├── scholarships/    # NEW Scholarships explorer
│   │       ├── universities/    # NEW University finder
│   │       └── insights/        # NEW Market insights
│   ├── pubspec.yaml
│   └── assets/
│
├── docs/                        # Documentation + diagrams
│   ├── ARCHITECTURE.md
│   ├── SETUP.md
│   └── diagrams/
│       ├── 4.1_system_architecture.svg
│       ├── 4.2_work_breakdown_structure.svg
│       ├── 4.3_activity_diagram.svg
│       ├── 4.4_sequence_diagram.svg
│       └── 4.5_class_diagram.svg
│
├── scripts/                     # PowerShell helpers
└── README.md                    # This file
```

---

## 🚀 Quick Start

### 1. MongoDB Atlas (free tier)
Sign up at https://cloud.mongodb.com → create M0 cluster → copy connection string.

### 2. Backend
```powershell
cd careeriq\backend
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
Copy-Item .env.example .env
notepad .env           # Set MONGO_URI and JWT_SECRET
flask --app wsgi seed  # Seeds all collections (careers, skills, scholarships, universities, insights)
python wsgi.py         # API on http://localhost:5000
```

### 3. Frontend
```powershell
cd careeriq\frontend
flutter pub get
flutter run -d chrome --web-port 8080
```

### 4. Admin account (optional)
```powershell
cd careeriq\backend
flask --app wsgi create-admin
```

See `docs/SETUP.md` for full setup, Android/phone deployment, and troubleshooting.

---

## 🧪 Testing

```powershell
cd careeriq\backend
python -m pytest -v          # 475 tests, in-memory DB
```

---

## 🆕 New API Endpoints (Phases 11-13)

### Scholarships
- `GET /api/scholarships` — list with filters (level, country, funding_type, q)
- `GET /api/scholarships/<slug>` — single scholarship detail
- `GET /api/scholarships/stats` — aggregate counts

### Universities
- `GET /api/universities` — list with filters (province, sector, program, q)
- `GET /api/universities/<slug>` — single university detail
- `GET /api/universities/by-program/<program>` — universities offering a program
- `GET /api/universities/stats` — aggregate counts

### Internships
- `GET /api/internships` — live (Himalayas API, `is_live: true`) + featured Pakistani internships, with `live_count` / `featured_count`
- `POST /api/internships/refresh` — refresh live internships now (signed-in users, 5 per hour; automatic every 6 hours)

### Market Insights
- `GET /api/achievements/verify/<credential_id>` — public certificate check
- `GET /api/insights` — all career insights
- `GET /api/insights/<career_slug>` — single career's market data
- `GET /api/insights/top-growing` — top 5 fastest growing
- `GET /api/insights/top-paying` — top 5 highest paying

---

## 👥 Authors

- **Ayesha Alvi** — Backend + System Design
- **Areej** — Frontend + UX

**University:** BSCS Final Year Project · 2026

---

## 📄 License

Educational use only. Not for commercial deployment without permission.
