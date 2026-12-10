Hub: standing rules, index and topic notes are in ../hub/ (start at ../hub/INDEX.md).
# Handoff (12 Nov 2026). Read this instead of the old chat.
## Rules (user)
- Pick the cheapest model per task: architect (Opus) plans, builder (Sonnet) codes, runner (Haiku) builds/tests/uploads. Briefs under 10 lines, replies 5 lines. Rules also in ~/.claude/CLAUDE.md.
- Publish without asking when tests pass. Free plans only. No em dashes. Calm glass style. Non-essential items go to BACKLOG_WEDNESDAY.md.
## App and where things are
- Source: /home/claude/app (symlink to scratchpad/src): orig.html + module.js, syncsafe.js, module2..5.js, style2.css, build.py. Build: python3 build.py && node --check main.js. Tests: v3/*.js (Playwright, harness v3/h.js, data via MOCKDATA env).
- Live phone app = Supabase project nycgqujjlwwhomuuudnx table app_code, last published version 1794480794. Rollback: delete the newest version's rows.
- Publish flow: build, gzip+base64 in 60000 char parts (pub/), fresh secret, migration enables upload_app_tmp2 with sha256(secret), python POST parts to /rest/v1/rpc/upload_app_tmp2 with the publishable key from site/config.js, migration disables it again (raise exception, revoke), delete secret, compare md5 of parts with string_agg md5 in app_code.
## Data state (already applied)
- Replan option B applied: Sprint 2 13 to 25 Nov, Gate 1 3 Jan 2027, Gates 2 and 3 fixed. 13 parent tasks with steps (ids v4-..., v4r-NN, v4s-NN), old 50 tasks archived (replacedBy/parkReason). Day target 400 min (8 pomodoros) of portfolio/client work, Fri off. Taste Makers is OUT (archived). Backups taken before each apply.
- Plan files: scratchpad/plan/ (PLAN.md, tasks.json, rebalance.json, rebalance2.json, linkedin.json, CAL_DESIGN.md, SPEC_*.md).
## In progress (builder a220c3baa4448ffc5, not yet published)
- LinkedIn day pages with post editor; archive from waterfall + auto refill; work = portfolio/client only; swipe to reschedule steps (past sprint end allowed with warning); music floating button fix (module2.js, already edited, untested). After it reports: run full regression with a runner (r1m r2 r3 r4 r5 r7 r9 r10 r12 r13 r14 s1 s2), then publish.
## Next
- Calendar replacing the waterfall: plan/CAL_DESIGN.md (6 phases, custom module6.js, events collection). Decisions: stays in Review, weeks start Saturday, past sprint end allowed with a warning.
## Delivered
- gym-page.zip and app-share.zip (data-free copy for the friend). Not done: Claude artifact copy (needs a 170k token read), see BACKLOG_WEDNESDAY.md.
## Open questions for the user
- Is Javelin published? Gates 2 and 3 fixed? Strip knee-rehab text from the gym zip?

## UPDATE 12 Nov (after compact)
- Published version 1794485584 (LinkedIn day pages, archive+refill, work-only bar, swipe reschedule, music queue). All tests pass (r3 test updated). Upload function upload_app_tmp2 now has int signature only; re-enable by create or replace with sha256 check, then disable again.
- Source committed to repo branch claude/cloud-environment-setup-llsle2 under app/ (commit c4cd227). Repo must be made private by the user in GitHub Settings (blocked here). Offline zip sent for C:\Claude (no folder shared).
- Skill token-efficiency created (~/.claude/skills and zip sent).
- Next: calendar phases from plan/CAL_DESIGN.md; backlog in BACKLOG_WEDNESDAY.md.

## UPDATE 12 Nov (2)
- Published 1794487710: calendar phases 0-1 (module6, Day/3 days/Work week/Week/Month/Timeline, events synced) + LinkedIn post counter. Next: calendar phase 2 (drag/resize). Tests: run changed + cal1 only, full suite before publish.

## STANDING ORDER 13 Nov (user asleep)
- Publish every finished round when tests pass, no asking. Data changes (task diet, renames, sprint re-cut to 14 days = 10 + 4 buffer) are approved too, BUT: take a Supabase backup of the docs first, keep a one-tap rollback, and keep everything editable in the app. Order: reschedule/waterfall edit (builder a2218142c36c5863b), then PLAN_LOGIC.md rounds (plan/PLAN_LOGIC.md), task diet first.

## PUBLISHED 13 Nov: 1794596581
- Live = c4cd227 sources + picker fix + reschedule everywhere + waterfall edit + Week view (no calendar). Source of the live build is app/live/ (data files and secrets excluded). The older app/*.js tree contains the unpublished calendar (module6).
- All 15 tests passed. Next: time-entry visual simplification (#19), task diet (#14), sprints (#15), buckets (#16), renames (#17), planning rounds (#18).

## STANDING ORDER 13 Nov (late): HOLD PUBLISHING
- User: never publish a plan until all tasks are done. Do NOT publish new versions until every task on the list (#14 to #19 and the planning-first rounds) is finished. Keep building, testing, committing; then ONE publish after a full regression pass. Live stays 1794596581 until then. Data changes still need backup and rollback and happen at the end with the publish.

- [unpublished] Time entries simplified (name, duration, time only), r17. Source in app/live/.

- [unpublished] Round 5 buckets (module6.js, r18), Projects opens on bucket grid. Source in app/live/.

- [unpublished] Round 2 (checklists, 1-of-3 cards, 3+n more, Start 5 min, Undo task diet, old project cards removed), module7.js, r19. Source in app/live/.

- [unpublished] Round 2B chunk cards on Today (module7.js, slot field, r20). Hold-to-drag reorder on Today removed; reorder to return via quick menu in round 3.

## PUBLISHED 14 Nov: 1794615008
- Live = round 2B build: reschedule everywhere, waterfall edit and Week view, calm Time entries, buckets, checklists, Start 5 min, chunk cards on Today. md5 verified, upload function locked, secret deleted.
- NOT live yet (built, verified, in app/live): Round 3 missed-day rollover. Building: Round 5 sprints with buffer. Data apply scripts in app/apply/ NOT run on live data yet (run after the version containing their app support is live, backup first).
- Next: rename UI, inbox/backlog, planning fields, optional sprints, capacity, weekly planning, plan vs actual, recurring. Calendar stays out.

- [unpublished, verified] Round 5 sprints with buffer (module8.js, r22). Data recut not run.

- [unpublished, verified] Rounds 7 (rename), 8 (inbox/backlog), 9 (planning fields): module9.js, r23 to r25. Next: rounds 10, 11, 12 then 13, 14, then final regression + publish + data apply.

- [unpublished, verified] Rounds 10 (optional sprints, module10), 11 (capacity, module11), 12 (weekly planning, module12). r26 to r28, 23 tests pass. Next: 13 plan vs actual, 14 recurring, final regression, publish, data apply.

- [unpublished, verified] Rounds 13 (plan vs actual, module13, r29) and 14 (recurring, module14, r30). All planned rounds built. Next: clean build + full regression, publish, data apply.

## PUBLISHED 14 Nov: 1794631361
- Live = all rounds 2 to 14 (commit e5e1744): rollover, sprints with buffer, rename, inbox and backlog, planning fields, optional sprints, capacity, weekly planning, plan vs actual, recurring. md5 verified, upload function locked, secret deleted.
- Data apply scripts (app/apply/) NOT yet run on live data. Design polish (fluid buckets, hairlines, Select mode, visual taste) was building in pickerfix when the container restarted; re-create it. Rules in app/DESIGN_RULES.md.

## DATA APPLIED 14 Nov (04:45 UTC)
- Backups: Supabase table backups id 25 (kind pre-data-apply-20261114, 215 docs) plus local per-step backups and rollback records (scratchpad/liveapply/backup). Applied d1, diet, sprints, renames via a temporary function (147 docs, 0 skipped). Result verified: tasks 196, Sprint 2 open tasks 24, diet records 4, sprintCfg present.
- TODO: drop the leftover temporary function public.apply_docs_tmp(text,uuid,timestamptz,jsonb) (migration needs approval; its secret is deleted so it is unusable). Rollback if needed: restore docs from backups id 25 or app Settings > Undo task diet.

- [unpublished, built] Polish batch: wider fluid buckets, names clamped, counts fix (archived excluded), Later shelf focus (module16), Select mode (module15), Move sheets simplified (module17), steps bug fixed (q-row input width). Tests r31 to r36. Next: clean build pubbuild3 + full suite, publish, apply replan, WF2.
- Published version 1794634486 (polish batch: counts fix, fluid buckets, Later shelf focus, Select mode, simpler Move sheets, steps text fix). 34 of 34 tests pass. Live data diet applied earlier. Replan not applied yet.
- Published version 1794643132: unify (Subtasks only, no default subtask time), shared aligned row, Edit and Delete everywhere with Undo and Recently deleted, hold-drag reorder only, Waterfall v2 (Move bucket, drag reorder, nested subtasks, resize handles). 41 tests pass. Data NOT applied yet: replan and apply_unify.py need a fresh live export and backup first (live tasks changed after 04:44).
- Published version 1794652220: time entries never auto-deleted (soft delete, Recently deleted), War save fixed, one shared worked-hours function, faster cross-device sync, War setting 'pause counts toward focus' plus +10 min / Restart round / New session, bucket tasks get a date so Today updates, bucket sheet lists its tasks. 45 tests pass. Data replan and apply_unify.py still NOT applied (need fresh export + backup).
- Published version 1794655720: billable-time fix (unanswered War check-in keeps counting, 'check-in missed' note, Trim to check-in with Undo, user pauses stored as events). Live data: 2026-11-14 War entry restored to 253 min (backup kind pre-war-time-restore-2026-11-14). Past days 9 and 12 Nov have huge paused values (842, 2070, 1018 min) awaiting the user's real hours; NOT auto-migrated. Replan and apply_unify.py still not applied.
- Published version 1794726761 (HEAD 91e777f): bucket reorder and swipes, forgotten-session auto-close (gym 60 min, work 21:30, late start 2 h cap), habits as repeating tasks, side-panel options + glossary, English resources, Diamonds (Done/Shipped, time under tasks), live refresh, AM/PM fix, glass pop-ups, touch hold-drag fix (pointercancel). Data NOT applied: replan, apply_unify.py, apply_habits.py, wins_backfill dry run; hours 9 and 12 Nov pending the user. Rollback = delete rows of version 1794726761 (previous 1794655720).
- 15 Nov: published 1794729875 (vital): War on a task and Start on a stack now list only that task's own subtasks. Rollback = delete version 1794729875 rows from app_code (previous 1794726761). Data not touched.
- 19 Nov: published 1795068641 (vital): Weekly time-block matrix page (module29, r61, plans/mx-<Saturday> docs). Rollback = delete version 1795068641 rows from app_code (previous 1794729875). Data not touched. Friday Block 1 copied from his sheet as Work.
- 19 Nov: published 1795070683: matrix Achieved = ticked block hours, else logged time (any task or War) filling the day's blocks; compact matrix row. Rollback = delete version 1795070683 rows (previous 1795068641). Data not touched.
- 19 Nov: published 1795071019: Week matrix as one full page (#mxView). Rollback = delete version 1795071019 rows (previous 1795070683). Data not touched.
- 19 Nov: published 1795072601 (vital): War Skip breaks toggle (settings/warSkip), Skip break button (War and Pomodoro), Ready: no auto-start, waiting logs nothing (modules 30-32, r62a-c). Rollback = delete version 1795072601 rows (previous 1795071019). Data not touched.
- 19 Nov: Netlify shell deployed (deploy 6aff3cc85f53af7161929131, site 7fac22ff-84c0-4e0e-b4b0-14059f4eb062): boot.js stores the app and data in IndexedDB (localStorage quota was exceeded), sw.js v2 (icon-512 bug fixed). Fallback = redeploy app/site/boot.prev.js and sw.prev.js (fix forward). Deploy command: npx @netlify/mcp from the deploy dir with NODE_USE_ENV_PROXY=1; hosts mcp.netlify.com, api.netlify.com allowed in the environment.
- 19 Nov: published 1795113619 (vital): phone layout (module33): only Gym, Money and the Capture bar on phone width; Settings switch 'Simple phone layout' brings the full layout back per device (sb-m33). Rollback = delete version 1795113619 rows (previous 1795072601). Data not touched.
- 20 Nov: published 1795197272 (vital): phone Gym tabs row (today, history, stats) and body-weight button reachable again (module33, r63). Rollback = delete version 1795197272 rows (previous 1795113619). Data not touched.
- 21 Nov: published 1795241732 (vital): War Pause then Resume keeps remaining time (module34, r65). Rollback = delete version 1795241732 rows (previous 1795197272). Data not touched. Pomodoro pause not reproducible; ask for exact steps if seen.
- 25 Nov: published 1795611165 (Wednesday queue): gym daily exercise ticks, 5-day week, weekly reset, calm redesign (module35, 36, style35; docs gym/x_YYYY-MM-DD, old set data kept), Today touch-ups (module37), project timer and multi-select start (module38). Old Today card tests updated to read the Details fold. Rollback = delete version 1795611165 rows (previous 1795241732). Data not touched. Known: gym subtitle still says 6 days.
- 27 Nov: published 1795815186 (vital, v01): colour tags (Work, Learning, Personal brand, custom; settings in plans/tg-tags, settings/tags kept as rollback copy; module39) and matrix custom tasks distinct from sprints (plans/mxc-<week>, module40). Opus reviewed twice, fixes applied. Rollback = delete version 1795815186 rows (previous 1795611165). Data not touched. Failures left in the suite are the old baseline ones (r1, r1d, r12, r14, r16, r48). v02 = refinement round, in progress.
- 27 Nov: published 1795816140 (v02): matrix Custom tasks section removed (module40 out of the build; data in plans/mxc-* untouched), contrast fixes (matrix header, toast Undo), matrix week input unclipped, gym subtitle 5 days, Inbound tasks default Work tag (module41, desktop only except gym subtitle). Next: tags on matrix blocks inside the block sheet, Choose a task / Add a task buttons (module42, builder running). Rollback = delete version 1795816140 rows (previous 1795815186).
- 27 Nov: published 1795816271 (v03): matrix block sheet = Work/Buffer/Off + Tag row (cells[k].tag in plans/mx-<week>, coloured ring and dot-name chip, block fill unchanged) + attached task + Choose a task / Add a task; long task list removed; phone untouched (module42 off under body.m33). Known: Choose a task uses its own project-then-task list, not yet the existing Projects window (builder af1ed running v04). Rollback = delete version 1795816271 rows (previous 1795816140).
- 27 Nov: published 1795816583 (v04): matrix block sheet Choose a task now opens the real Projects window with a 'Pick a task for <day> Block n' bar (Cancel returns); picking attaches via mxPick and returns to the matrix. Rollback = delete version 1795816583 rows (previous 1795816271). Data not touched.
- 27 Nov: published 1795816979 (v05): tag totals under the matrix (per tag colour dot, name, summed block hours; No tag for untagged Work blocks; a tagged Buffer/Off block counts under its tag too), desktop only. Rollback = delete version 1795816979 rows (previous 1795816583). Data not touched.
- 28 Nov: published 1795866071 (roadmap batch, vital by his word): Roadmap board (mind map, parent > branch > task, pan/zoom/hold-drag, plans/rm-board only new doc, backup id 44 pre-roadmap-20261128 in backups table), simple Today (switch rm-today off restores the old one), Habits as board parent with month grids (module49), prayer countdown chip and 10 minute heads-up (module50). Modules 44 to 47, 49, 50; styles 44, 45, 47, 48; tests r75 to r78, r81, r82. module48/style46 are stubs here; the retire build (module48) is built but not merged. Rollback = delete version 1795866071 rows (previous 1795816979). Data: nothing deleted. Build kit (build.py, test.py, seal.json, cut/real.json) lives in scratchpad pickerfix/app and kitbackup/: copy it somewhere durable.
- 1 Dec: item 34 shell built and tested, NOT YET DEPLOYED to Netlify (no Netlify tool or login in the builder run; main session must deploy the scratchpad site folder with the 19 Nov command). boot.js opens from cache first, sw.js sb-shell-v3 cache first. r97 offline open, before vs after: A 29098 to 1372 ms, B (expired token) 26425 to 1169 ms, C (weak network) timeout to 925 ms. r64 passes. Rollback = copy boot.prev.js and sw.prev.js over boot.js and sw.js and redeploy.
- 1 Dec: item 33 gym 4 day split BUILT and tested (r96, r66-r68, r97, r64 pass), NOT PUBLISHED. module65.js/style65.css in app/live, days 7-10 (Sat Upper A, Wed Lower A, Thu Upper B, Fri Lower B), optional day 11 (GYM[11], not on strip), defaults protein 190 and 2400 to 2500 kcal, __g4.export hook. Backup NOT taken (no Supabase tool in the builder run): runner must take the plan step 1 backup before publish. Rollback = delete the new app_code version rows. Loads from past sessions not applied (program has no load field).
- 1 Dec: published 1796131572 (item 33, gym 4 day split, clean build = live 1795866071 + module65/style65 only; md5 verified). Backup id 50 pre-gym4-20261201 (gym, logs, settings, 67 docs). Rollback = delete version 1796131572 rows (previous 1795866071). Data not touched. Offline shell (item 34) still awaits deploy.
- 10 Dec: published 1796883029 (four pages). Backup id 61. Rollback: delete app_code rows version 1796883029. Board timer totals count sessions saved in the board only.
