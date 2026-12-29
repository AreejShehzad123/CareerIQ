# How career recommendations are calculated

CareerIQ ranks careers with fixed rules. It is not a trained model, and **no accuracy is claimed**: that would need students whose real career is known, and the app has none yet.

A match of 72.6 is a score out of 100 under these rules. It is not a 72.6% chance of success in that career.

## The four parts

Every career in the catalog gets up to four scores from 0 to 100.

| Part | Weight | How it is scored |
|---|---|---|
| Skills | 40 | For each skill the career needs: your level divided by the needed level, at most 1. A skill you did not rate counts as 0. The score is the average times 100. |
| Personality | 25 | Your four-letter type against the types listed for the career. Best match counts: 4 equal letters 100, 3 letters 80, 2 letters 55, 1 letter 30, none 10. |
| Interests | 25 | The average of your percentages for the career's three RIASEC letters. A letter on which you scored 0 is left out of the average. |
| Interview | 10 | The average of your last three mock interviews, divided by the points the career asks for (60 to 100, depending on the communication skills it needs), at most 100. |

The overall match is the weighted average. If you have not finished a part, it is left out and the other weights are scaled up to total 100. Without an interview they become 44.4, 27.8 and 27.8.

The field of study is not used in this ranking.

The weights are in `backend/app/recommendations/weights.json`. They were chosen by judgement, not learned from data. The four must total 100, otherwise the server refuses to start. After changing them, raise `RANKING_VERSION` in `service.py`, so that saved rankings are calculated again.

## Worked example

This student is made up: type INTJ, interests R 55, I 85, C 65, interview average 66. The career is Data Engineer.

**Skills**

| Needed skill | Needed | Student | Share |
|---|---|---|---|
| Programming | 4 | 4 | 1.0 |
| Python | 4 | 4 | 1.0 |
| Problem solving | 4 | 4 | 1.0 |
| Databases | 5 | 3 | 0.6 |
| Cloud | 4 | not rated | 0 |
| DevOps | 3 | not rated | 0 |
| System design | 4 | not rated | 0 |

3.6 / 7 = 51.4

**The other parts**

- Personality: INTJ is listed for this career, so 100.
- Interests: the career's code is IRC, so (85 + 55 + 65) / 3 = 68.3.
- Interview: the career asks for 60 points and the student has 66, so 100.

**Overall**

| Part | Score | Weight | Points |
|---|---|---|---|
| Skills | 51.4 | 40% | 20.6 |
| Personality | 100 | 25% | 25.0 |
| Interests | 68.3 | 25% | 17.1 |
| Interview | 100 | 10% | 10.0 |
| **Total** | | | **72.6** (72.7 if the rounded points are added) |

A test (`tests/test_recommendation_weights.py`) checks this example against the code.

## Does a small change of the weights change the ranking?

One weight was moved by 5 or 10 points and the other three were rescaled to total 100. This shows how **stable** the ranking is, not how **correct** it is. A stable ranking can still be wrong.

Run it again with `python scripts/weight_sensitivity.py`.

Now: 1. Data Engineer (72.6), 2. QA and Test Engineer (72.1), 3. Mobile App Developer (71.7), 4. Software Engineer (70.8), 5. Machine Learning Engineer (70.1)

| Weight | Change | First place | Top 5: in / out | Biggest move in top 10 |
|---|---|---|---|---|
| skills | 40 -> 30 | same | same | 1 |
| skills | 40 -> 35 | same | same | 0 |
| skills | 40 -> 45 | same | same | 1 |
| skills | 40 -> 50 | same | Data Scientist / Machine Learning Engineer | 3 |
| personality | 25 -> 15 | same | same | 0 |
| personality | 25 -> 20 | same | same | 0 |
| personality | 25 -> 30 | same | same | 0 |
| personality | 25 -> 35 | same | same | 0 |
| interests | 25 -> 15 | now Mobile App Developer | Data Scientist / Machine Learning Engineer | 9 |
| interests | 25 -> 20 | same | same | 6 |
| interests | 25 -> 30 | same | same | 0 |
| interests | 25 -> 35 | same | same | 1 |
| interview | 10 -> 0 | same | DevOps Engineer / Machine Learning Engineer | 2 |
| interview | 10 -> 5 | same | same | 1 |
| interview | 10 -> 15 | same | same | 6 |
| interview | 10 -> 20 | same | Data Scientist / Software Engineer | 7 |

First place kept in 15 of 16 changes, the same five careers in 12 of 16.

What it shows for this student:

- Data Engineer stays first except when interests lose 10 points.
- The first five scores are only 2.5 points apart, so their order means little. Read them as a group.
- Personality has almost no effect here, because the leading careers all suit this type.

The same check was run on the two students who had finished all three assessments. Their first career never changed (32 of 32 changes), but the five leading careers stayed the same in only 18 of 32. Three students are too few for a general conclusion.
