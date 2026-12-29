# Architecture

```
Flutter app (web + Android)  --HTTPS/JSON-->  Flask API  -->  MongoDB Atlas
                                                  |--> optional: SMTP server, AI service (keys stay on the server)
```

## Folders
```
backend/app/config.py          environment configuration (.env)
backend/app/extensions.py      MongoDB handle, rate limiter
backend/app/db/                schema/indexes (ensure_schema) and seed loader
backend/app/routes/            API blueprints (health, catalog; auth, profile, ... in later phases)
backend/app/services/          scoring, recommender, gap analysis, interview, PDF (later phases)
backend/seeds/*.json           career, skill and question data (edit/extend these)
frontend/lib/core/             theme (design A tokens), API client, router, responsive shell
frontend/lib/features/         one folder per module
```

## MongoDB collections
| Collection | Purpose |
|---|---|
| users | accounts, hashed passwords (Argon2), profile, role |
| refresh_tokens, password_resets | hashed, revocable, auto-expiring (TTL) |
| skills, careers | seeded catalog (55 skills, 59 careers) |
| personality_questions, interest_questions, interview_questions | seeded question banks |
| assessments | one document per user per type (personality / skills / interests) |
| interviews | voice interview sessions, transcripts, scores |
| recommendations | ranked careers with per-component explanations |
| roadmaps, reports | learning plans, generated report log |
| numerology_profiles | **separate** from all career data; never read by the recommender |

There are no SQL migrations in MongoDB. `flask --app wsgi init-db` / `seed` are idempotent and safe to re-run.

## API

### Public (phase 1)
- `GET /api/health`
- `GET /api/catalog/skills`
- `GET /api/catalog/fields`
- `GET /api/catalog/careers?q=&field=&page=&per_page=`
- `GET /api/catalog/careers/<slug>`

### Authentication (phase 2)
- `POST /api/auth/signup` – body: full_name, email, password, education_level, field_of_study, accept_terms
- `POST /api/auth/login` – body: email, password, remember_me
- `POST /api/auth/refresh` – body: refresh_token (rotates: old token is invalidated)
- `POST /api/auth/logout` – body: refresh_token (revokes just this session)
- `POST /api/auth/forgot-password` – body: email (always returns 200 — no email oracle)
- `POST /api/auth/reset-password` – body: token, new_password (invalidates ALL refresh tokens for that user)
- `GET /api/auth/me` – requires `Authorization: Bearer <access_token>`

Rate limits (per-IP): signup 5/min, login 10/min, forgot-password 3/min, reset 5/min.

### Admin (phase 10)
Every endpoint requires an admin bearer token (`@admin_required`). The admin
role is created ONLY through `flask --app wsgi create-admin`; signup cannot
grant it.

- `GET /api/admin/stats` – headline counts across users and activity
- `GET /api/admin/recent-signups?limit=` – latest signups for the dashboard
- `GET /api/admin/users?page=&per_page=&q=&role=` – paginated user search
- `GET /api/admin/users/<id>` – one user + per-user usage stats
- `PATCH /api/admin/users/<id>` – change `role` or `is_active`. Admins cannot
  change their own role or deactivate themselves.
- `DELETE /api/admin/users/<id>` – delete user and cascade owned data
  (assessments, interviews, recommendations, roadmaps, reports, numerology).
  The last remaining admin cannot be deleted.
- `GET /api/admin/careers?page=&per_page=&q=&field=` – paginated catalog
- `POST /api/admin/careers` – add a new career; validates slug uniqueness,
  RIASEC letters, MBTI codes, and that every `required_skills` id exists.
- `PUT /api/admin/careers/<slug>` – patch an existing career
- `DELETE /api/admin/careers/<slug>` – remove it and prune it from any cached
  recommendations and roadmaps that reference it.

### Hardening (phase 10)
- Every response carries an `X-Request-Id` header; clients can also supply one
  and it round-trips — useful when the user quotes it in a support request.
- Rate limits are per-IP in production, disabled under `testing=True` so the
  pytest suite can fan out without being throttled.
- Deactivating or demoting a user revokes ALL of their refresh tokens so
  existing sessions can't survive.
- Admin-related `PATCH`/`DELETE` have their own stricter rate limits.

### Numerology (phase 9): traditional reflection, SEPARATE
- `GET /api/numerology/numbers`, `GET /api/numerology/numbers/<n>`: meaning of each number (public)
- `GET`, `POST`, `DELETE /api/numerology/profile`: the student's name, birth date and five numbers
- `GET /api/numerology/career-insights`: traditional tendencies next to the student's matches

**IMPORTANT separation**: this module never feeds the recommender. `test_recommendations.py`
checks that the recommender's source contains no reference to it. It has no scientific basis,
and the app says so.

### Certificates
- `GET /api/achievements/verify/<credential_id>`: public. Tells only what is printed on the
  certificate (name, title, date). The app page is `/#/verify/<credential_id>`.

### Reports (phase 8)
- `GET /api/reports` – list the user's report metadata (no bytes).
- `POST /api/reports` – generate a new PDF from the user's latest data.
  Returns metadata including size, assessments completed, interviews count.
- `GET /api/reports/<id>` – single report metadata.
- `GET /api/reports/<id>/download` – returns the PDF bytes (`application/pdf`).
- `DELETE /api/reports/<id>` – removes it.

The PDF is built server-side with reportlab (pure Python, no system packages).
Its sections: profile, assessment results, top 10 career matches, skill gaps
against the #1 match, saved roadmaps, mock interview history. Sections missing
data get a short "take the assessment" callout instead of being omitted.

### Voice mock interview (phase 7)
- `GET /api/interviews/categories` – distinct question categories (intro,
  behavioural, problem_solving, communication, ethics, adaptability, motivation,
  closing).
- `GET /api/interviews` – summary of the user's past sessions.
- `POST /api/interviews` – start a new session; body may include
  `question_count` (3–10, default 5) and `category`.
- `GET /api/interviews/<session_id>` – full session (questions, answers, scores,
  summary).
- `POST /api/interviews/<session_id>/answer` – submit one answer; body is
  `{question_id, transcript, duration_seconds}`. Returns per-metric scores.
- `POST /api/interviews/<session_id>/complete` – finalise the session and
  compute the summary.

Scoring is deterministic and requires no external API:
- **Delivery** = average of three sub-scores — length (ideal 45–180s), pace
  (ideal 110–160 wpm), and filler-word ratio (<2% of words = 100).
- **Content** = the better of two shares: words of the question that appear in the answer, or
  key points a good answer in this category makes (situation, challenge, action, result). Any
  answer gets at least 40, an empty one 0. With an `OPENAI_API_KEY` a model reviews the content
  instead and adds short feedback; if it fails, the rules apply.
- **Overall** = `0.6 * delivery + 0.4 * content`.

The Flutter client collects the transcript either through typed input (always
available) or the browser's Web Speech API in Chrome (JS interop, isolated to a
single file). The server receives only the text, never audio.

### Skill gaps & learning roadmaps (phase 6)
- `GET /api/gaps/<career_slug>` – per-skill breakdown: user level vs required level,
  gap size, coverage %, priority band (high/medium/low). Read-only; nothing is
  saved.
- `GET /api/roadmaps` – summary list of the user's saved roadmaps.
- `POST /api/roadmaps/<career_slug>` – (re)generate a step-by-step learning
  roadmap for that career. Preserves `completed` flags on any step that was
  already checked off in the previous roadmap, so a regenerate never wipes the
  user's progress.
- `GET /api/roadmaps/<career_slug>` – the full roadmap with all steps.
- `DELETE /api/roadmaps/<career_slug>` – remove.
- `POST /api/roadmaps/<career_slug>/steps/<step_id>/toggle` – flip the completion
  flag on one step.

Roadmap generation is templated per skill category (software, data, cloud,
design, management, communication, …). Each gap produces 3–4 concrete steps with
a type (course / project / book / practice / lab …), a title, a short
description, and a rough weeks estimate. No URLs or branded course names are
hard-coded; the student picks the platform.

### Career recommendations (phase 5)
- `GET /api/recommendations?page=&per_page=&min_score=` – ranked list of all careers
  for the signed-in user, each with an explainable per-component breakdown. If no
  assessment has been completed, returns `status: "needs_assessments"`.
- `POST /api/recommendations/generate` – force a recompute (used internally after
  each assessment submit).
- `GET /api/recommendations/<slug>` – one career's full explanation.

Scoring weights: `skills 40, personality 25, interests 25, interview 10`. If a
component is missing, it's dropped and the remaining weights are re-normalised to
100 so the overall is always on a 0-100 scale. The recommender NEVER imports
anything from the numerology module; this is enforced by a test.

Per-component scorers:
- **Skills**: for each skill the career requires at level R, user coverage = `min(user_level, R) / R`.
  Average coverage across all required skills is the component score (0-100).
- **Personality**: exact match to any of the career's recommended MBTI types scores 100.
  Partial matches scale: 3 letters shared → 80, 2 → 55, 1 → 30, 0 → 10.
- **Interview**: average of the last 3 finished mock interviews against what the career needs (its
  highest level among the spoken skills x 20, at least 60). It is added only when at least one
  assessment is done.
- **Interests**: average of the user's RIASEC percentages for each letter of the
  career's own 3-letter code (e.g. "IRC" averages the user's I, R and C percentages).

Each submit on an assessment also runs the recommender so the dashboard's
`has_recommendations` flag and `recommendation_count` stay in sync.

### Assessments (phase 4)
All three assessments follow the same pattern: list questions/items → save partial
answers as the user goes (`/progress`) → submit a final answer set, which computes
and stores the result.

- `GET /api/assessments/personality/questions` – 40 MBTI-inspired Likert items
- `GET /api/assessments/personality` – current status + result for signed-in user
- `POST /api/assessments/personality/progress` – autosave (partial answers)
- `POST /api/assessments/personality/submit` – score, mark completed, return result
- Same pattern for `/skills` (except the question bank is at `/skills/items` and the
  submit body uses `ratings` not `answers`).
- Same pattern for `/interests`.

Scoring:
- Personality uses Likert values 1..5. For each dimension (EI/SN/TF/JP) we add +2 /
  +1 / 0 / -1 / -2 to the question's stated pole; a negative weight is applied to
  the opposite pole. The majority wins the dimension letter; the "strength" is the
  winner's share of that dimension's total (50% = balanced, 100% = all-one-sided).
- Skills average the 1..5 star ratings by type (`technical`, `soft`) and by category.
  Items at ≥4 stars become strengths, ≤2 stars become gaps.
- Interests averages 1..5 per RIASEC code, normalises to a 0–100 percentage, and
  takes the top-3 codes as the Holland code (e.g. "RIA").

Each submit also updates the dashboard's assessment count via `/api/profile/dashboard`.

### Profile and personal dashboard (phase 3)
- `GET /api/profile/me` – full profile for the signed-in user
- `PUT /api/profile/me` – partial update: any field you don't send is left alone. Email and
  role are intentionally not editable here.
- `POST /api/profile/change-password` – requires current password; on success revokes every
  refresh token for the user, so other devices are signed out.
- `GET /api/profile/dashboard` – returns `profile_completeness`, assessment statuses,
  recommendation and interview counts, and a single `next_action` the UI can act on.

### Auth design decisions
- **Argon2id** for password hashing (OWASP recommended). The hash itself encodes salt
  and parameters; we auto-rehash on login when defaults change.
- **Access tokens**: short-lived JWT (HS256, 30 min default). Carries `sub` and `role`
  so admin checks avoid a DB round-trip.
- **Refresh tokens**: opaque random strings. The client receives the plain value;
  the server stores only a SHA-256 hash with a TTL index (14 days default). Every
  `/refresh` deletes the stored token and issues a new one — a stolen refresh token
  works at most once.
- **Password reset tokens**: same scheme as refresh tokens (SHA-256 hash, TTL 30 min),
  single-use. Consuming one also deletes ALL of that user's refresh tokens.
- The signup endpoint cannot grant the admin role. Admins are created via
  `flask --app wsgi create-admin`.

Errors always look like `{"error": {"code", "message", "details"?}}`.

## Build phases
| # | Scope | Status |
|---|---|---|
| 1 | Foundation: Flask + MongoDB, seed catalog, Flutter shell in design A, catalog browser | done |
| 2 | Signup, login, logout, refresh, forgot/reset password | done |
| 3 | Profile, settings, personal dashboard | done |
| 4 | Personality (MBTI-inspired), star skills, interests assessments with saved progress | done |
| 5 | Ranked career recommendations with explainable scores | done |
| 6 | Skill gap analysis and learning roadmaps | done |
| 7 | Voice mock interview (speech-to-text + rule-based scoring, optional AI review) | done |
| 8 | Progress tracking and PDF reports | done |
| 9 | Numerology module (separate) | done |
| 10 | Admin, hardening, final documentation | done |
