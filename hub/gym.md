# Gym
- Program lives in code (GYM in app/orig.html), not data.
- Phone layout keeps the Gym page, its tabs row (today, history, stats) and the body-weight button (published 1795197272).
- Forgotten gym sessions auto-close after 60 min, entry kept.
## Queued (not vital, next window Tue 24 Nov 18:00 Cairo)
- 13 and 13b: redesign in the calm glass style plus a performance pass (no full re-render per set, no heavy writes).
- 16 Gym mode: wake lock, one big card with weight and reps prefilled from last session, one tap logs, rest timer with vibration, unlogged sets strip, offline.
- 17 Routine 6 to 5 days: push v1, pull v1, legs, push v2, pull v2. Legs alternate Rehab A and B by week parity.
- 18 Progress: checked sets and days persist and clear only at the new week (weeks start Saturday).
- Past sessions keep day index and names. No data change. Tests r66 to r68.
- 1 Dec (item 33, module65): 4 day split Sat Upper A (idx 7), Wed Lower A (8), Thu Upper B (9), Fri Lower B (10); optional day 11 not on the strip; old days 0-6 kept for history. Food line defaults 190 g and 2400 to 2500 kcal. Tests r96, r66 to r68.
## Open
- Strip knee-rehab text from the friend's gym zip? (asked 12 Nov)
- Gym tiles narrow for Arabic names (backlog).
- 9 Dec: Day 1 to 4 cycle published 1796827520 (module66). Opens the day after the last done one, done days ticked, reset button with Undo.
- 19 Dec (vital, module68): our 4 days kept, rhythm Day 1, Day 2, Rest, Day 3, Day 4, Rest; rest card walk 30 to 45 min; Day 1 shoulder press swapped for incline chest press (chest 12 sets per cycle). Published 1797671513. Diet plan from the coach pending (not found in repo or Drive).
