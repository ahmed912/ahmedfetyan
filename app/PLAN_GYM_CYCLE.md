# Gym: Day 1 to 4 cycle (9 Dec, his words)
Problem: the gym page opens the weekday's day (Sat, Wed, Thu, Fri). When he misses a day, it still opens by weekday, not the day he stopped at.

## Section 1 (builder): new file app/live/module66.js, appended after module65.js in build.py (and NEW tuple)
1. Names: GYM[7..10].t = "اليوم 1".."اليوم 4". Plans (f, g, sl) unchanged. Strip shows these names.
2. Cycle, not week. Order 7,8,9,10. Walk sessions (gSessions, oldest first) whose start >= cycle reset time (gDocs().cycle?.from, default 0) and whose day is in 7..10. Keep a done set; when all 4 are done the next session starts a new cycle (done set clears). Override g5Week(d) to return this cycle state per pos (rec = that session, state done/part like module65), so done days stay ticked and show the logged record.
3. g5Next(d): if today has a ticked doc, its pos. Else first not-done pos starting from (last session pos + 1), wrapping. If cycle complete, pos 0. No weekday logic anywhere (drop G4_DOW use and the "راحة النهارده" chip). gDefaultDay and the Today mini follow g5Next (module35 already wraps gDefaultDay).
4. Reset: a quiet text button under the strip, "ابدأ من اليوم 1". Tap sets gSet("cycle",{from:Date.now()}) and opens Day 1, toast with Undo (Undo restores the previous cycle doc). No new icons, calm glass style, existing classes.
5. No change to stored sessions. History keeps working (titles now read "اليوم N: ...").
6. Update v3/r67.js to the new rules: names, next-after-last across weeks (e.g. last done Day 2 on Sat, open on Tue shows Day 3), done days ticked, cycle completes then Day 1, reset makes Day 1 next. Run r66 r67 r68 at 390 and 1300.
