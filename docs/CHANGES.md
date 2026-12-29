# Changes made from the project guide

## Known faults in the guide
| # | Fault | Now |
|---|---|---|
| 1 | Study Timer totals fail | Fixed. Days are days in Pakistan. |
| 2 | My Analytics shows zeros | Real match, interview average, roadmap steps and skills chart. |
| 3 | Resume nearly empty | Phone, city, education, bio, skills, interests and careers are filled in. |
| 4 | Two quick picks in Compare fail | All four work, and the three market records reach their careers. |
| 5 | Only 50 of 59 careers | All careers are listed. Missing salaries say "No data". |
| 6 | Scholarship search + country too wide | Both filters must match. |
| 7 | "Remember me" had no effect | Without it the session ends with the tab or app, and after 1 day on the server. |
| 8 | Claims to correct | Interview counts 10 points; coach, market data and the "30%" text say what is true. |
| 9 | Old documents | Astrology replaced by numerology in the texts and diagrams. |

## Limits in the guide that are now built
- Password reset emails (needs SMTP settings)
- Fairer interview content score, and optional AI feedback
- Career Coach with optional AI
- Public page to check a certificate
- Admin form to add and edit careers

## Faults that the guide did not list
- The Compare table never appeared on the page because of a layout error.
- "Generate PDF" in the Resume Builder did not save a file.
- Reports could not be saved on Android.
- The reset link opened "404 not found", because it lacked the `#` that the web app needs.
- Market insights could be stored three times on the first visit.
- The coach found "hi" inside words such as "which" and answered with a greeting.
- The class diagram (4.5) did not open in a browser.
- An empty interview answer got 40% for content.
- The button on every scholarship did nothing. It now opens the website, and seven dead links were replaced.
- The US filter for scholarships also found Australia.
- The form to edit a career ran off the narrowest phones.
- Adding a certification again from the catalog reset its progress in the tracker.
- The bell showed three scholarship deadlines in no order. It now names the five soonest, live ones included.

## Added
- Certification tracker: set the progress in percent, change the status freely, or remove an entry.
- Live scholarships from the Scholars4Dev feed, refreshed every 12 hours. `LIVE_SCHOLARSHIPS=false` turns them off.
- "Recommended for your field" on Universities, Events and Certifications, from the top careers of the assessment and the field of study together (`GET /api/recommendations/for-me`). Every item says why it is suggested.
- Live events (dev.events, WikiCFP) and live certificates (Coursera, Microsoft Learn) in those sections, refreshed every 12 hours. `LIVE_EVENTS=false` and `LIVE_CERTIFICATIONS=false` turn them off.
- Students can save and unsave their recommended careers. `career_choices` keeps the student id, the career, the date and the rank shown. A saved career shows interest, not the career a student took up.

## Still limited on purpose
- Universities are not live: no public source lists the programs of Pakistani universities.
- Most live events are abroad or online, and WikiCFP entries are written by the organizers.
- Mentors have no booking: sample mentors are not real people, and the real ones have not joined.
- Market figures are estimates without a recorded source.
- Numerology stays separate from the career matches.
