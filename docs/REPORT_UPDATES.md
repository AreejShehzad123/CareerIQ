# Things in the FYP report that no longer match the build

Update these in the final report (Chapters 1.5, 3, 4 and 5):

1. **Database**: report says "Firebase or MongoDB" - the build uses **MongoDB Atlas**.
2. **Backend**: report says "FastAPI or Flask" - the build uses **Flask**.
3. **Career recommendations**: report implies a short list; the build ranks a **large catalog (59 careers now, extendable)** with filters and pagination.
4. **New modules not in the report**: interests assessment (Holland RIASEC style), numerology (traditional reflection, separate), explainable score breakdown.
5. **Terminology**: use "MBTI-inspired" - the questionnaire items are original, not the licensed MBTI instrument.
6. **Interview**: voice-based (browser/phone microphone -> speech-to-text -> fixed scoring rules; an AI review of the content is optional and needs a key). Behavioural cues support, but do not prove, a personality type.
7. **Catalog data**: skill requirements, MBTI/RIASEC fit and growth outlook are expert-defined starting values (see `backend/seeds/careers.json`). Describe them as curated, and validate with your supervisor or industry contacts.
8. **Career score**: skills 40, personality 25, interests 25, interview 10. A missing part is left out and the others are scaled to 100.
9. **Career Coach**: prepared answers chosen by keywords. It is real AI only when an `OPENAI_API_KEY` is set; the app shows which one is active.
10. **Market insights**: fixed estimates for 10 careers. They are not live and their source is not recorded, so describe them as estimates.
