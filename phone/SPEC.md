# Phone app SPEC (item 35, round F0). Builder contract.

Approved by Ahmed (1 Dec 2026): Android only. The Flutter app replaces the web phone layout (module33). module33 is hidden, never deleted; no data is changed by that.

Paths:
- R = /home/user/ahmedfetyan (git repo). P = R/phone (Flutter project, skeleton already builds a debug APK).
- A = /tmp/claude-0/-home-user-ahmedfetyan/a43a4871-81e3-5037-9abb-260f84a9877e/scratchpad/pickerfix/app (web build kit: orig.html, module*.js, build.py, v3/ tests, cut/real.json).
- SDK: `. /opt/sdk/env.sh` before any flutter command.
- MOCKDATA = A/cut/real.json (shape `{col:{id:data}}`). Never copy it into R.

Web source this spec was read from (the builder ports from these lines, copy text exactly):
- Shell and data API: R/app/site/boot.js lines 57-77 (set = upsert, update = rpc doc_update, delete, fetchAll, realtime).
- Outbox: A/orig.html lines 1652-1688 (store.set/update/del/add, sync chip copy).
- Merge ops: R/app/syncsafe.js lines 9-47 (SAFE set, eq, keyFn, arrDiff, diffObj, applyOps, applyToServer, slowMerge).
- Gym: A/orig.html 4860-4900 (GYM, MUSC, GYM_RULES), 4904-4911, 4996-5016 (body weight), 5035-5044 (goal, protein, quests); A/module35.js (tick docs, sessions); A/module36.js (today UI, hold sheet); R/app/PLAN_33_35.md Round 2 (4 day split, module65).
- Money: A/module.js 535-568 (FIN, FLOG, BUY, payItem, finSyncLog), 599-653 (settings/finance, FX, accounts), 690-835 (stats, chart, renderFinance, all sheets), 836-840 (buySheet), 1275-1278 and 1399-1400 (chart toggle).
- Capture: A/module33.js (bar), A/module.js 455-486 (capSaveText, CAPK), A/orig.html 4464-4469 (brAdd, brNextFriday).

---------------------------------------------------------------------
## 1. Decisions (final, builders do not revisit)

1. Two bottom tabs, text only: `Gym`, `Money`. No icons. Swipe left/right between tabs (PageView). The Capture bar sits on top of both tabs (as module33 does). There is no Capture tab.
2. Gym scope: Today only (week strip of 5 days, ticks, hold sheet for alternatives, food target line, body weight, rules). Gym History, Stats, XP level bar and the legacy set-by-set session stay on the web. Suggestion only: add History later if he misses it.
3. Money scope: the module33 Money page at parity (hero, chart toggle, 4 cards, Add button, all sheets) EXCEPT "My details" (encrypted vault) and the "Account info (encrypted)" field. The vault stays on the web; the phone never reads or writes `vault`.
4. The phone never runs the web's `finSyncAll` (bulk back-fill on load). It runs `finSyncLog` only for the one item saved or paid, as the web does in payForm and payItem.
5. Deletes in Money mirror the web exactly (hard delete of fin, finlog, acct, buy docs). Gym tick docs are never deleted (untick only). Nothing touches entries, timers or any billable time collection.
6. Local store: `sqflite` with raw SQL (no code generation). Tests use `sqflite_common_ffi`. This replaces "drift" from the plan.
7. Writes in collections that are in the web SAFE set (`logs, fin, finlog, buy, acct`) go to the server as `apply` (rpc doc_apply with diff ops), exactly like the web. Writes in `gym, settings, voice, notes` go as `set` (upsert of the whole doc).
8. The 5th gym day is optional: index 11, label `إضافي`. It is never auto-selected, never counted in "week done", and is meant for a rest day (Sun, Mon, Tue). The web must know index 11 too (see section 9).
9. Food targets: protein default 190 g, calories default range 2400 to 2500. Stored overrides in `gym/goal` (proteinT, kcalT) win. The phone never writes the defaults into data.
10. Language: Gym tab Arabic, RTL. Money and the Capture bar English, LTR, as on the web. Digits are Western (0-9) everywhere.
11. In-app update check is not built until Ahmed approves a new `phone/release` doc (Open question 1). Until then updates are a new APK link.
12. Web side: module33 is switched off by a new A/module66.js in round F6, only after Ahmed confirms the APK works on his phone, inside the edit queue window (Tue 18:00 to Wed 18:00 Egypt time).

---------------------------------------------------------------------
## 2. Server contract (same Supabase project, no schema change)

Table `public.docs`: columns `owner uuid, col text, id text, data jsonb, updated_at timestamptz`. One row per doc. Row level security by owner. Config (url and publishable key) is the same as R/app/site/config.js (`window.SB_CONFIG={url,key}`); copy both values into P/lib/config.dart as `const sbUrl=...; const sbKey=...;`.

Calls the phone makes (and only these):

| Name | Call | When |
|---|---|---|
| upsert | `from('docs').upsert({owner:uid,col,id,data,updated_at:DateTime.now().toUtc().toIso8601String()})` | outbox op `set` |
| doc_apply | `rpc('doc_apply',{p_col,p_id,p_ops})` | outbox op `apply` |
| doc_update | `rpc('doc_update',{p_col,p_id,p_patch})` | only inside the slowMerge fallback (doc_apply missing) |
| select one | `from('docs').select('data').eq('col',c).eq('id',i).maybeSingle()` | only inside slowMerge |
| delete | `from('docs').delete().eq('owner',uid).eq('col',c).eq('id',i)` | outbox op `del` (Money only) |
| pull | `from('docs').select('col,id,data,updated_at').inFilter('col',SCOPE).gt('updated_at',since).order('updated_at').range(from,from+999)` | incremental pull |
| pull settings | `from('docs').select('col,id,data,updated_at').eq('col','settings').inFilter('id',['finance','prefs'])` | every pull |
| full | same as pull without the `gt` filter, paged by 1000 | first sign in, once a day, pull to refresh |
| realtime | `channel('docs-phone').onPostgresChanges(event:all, schema:'public', table:'docs')` | while app is in foreground |
| auth | `auth.signInWithPassword(email,password)`, session persisted by supabase_flutter | login screen |

Not used by the phone: claim_import, auto_backup_if_due, make_backup, backup_data, restore_board, app_code, backups.

F2 step 1 (runner) confirms the two RPCs exist with SQL (Supabase MCP execute_sql, project id in R/app/PLAN_33_35.md Round 2 step 1):
`select proname,pg_get_function_arguments(oid) from pg_proc where proname in ('doc_apply','doc_update');`
Expected: `doc_apply(p_col text, p_id text, p_ops jsonb)` and `doc_update(p_col text, p_id text, p_patch jsonb)`. If different, stop and report.

SCOPE (pulled and stored locally): `gym, fin, finlog, buy, acct` plus `settings/finance` and `settings/prefs`. Written but not pulled: `logs, notes, voice`.

---------------------------------------------------------------------
## 3. Collections, ids and doc shapes

Dates are local device dates `YYYY-MM-DD` (same as web `iso(new Date())`). `ms` = `DateTime.now().millisecondsSinceEpoch`. `b36(n)` = `n.toRadixString(36)`. `rnd(k)` = k chars from `0123456789abcdefghijklmnopqrstuvwxyz` (Random.secure).

### gym (op: set)
| id | shape | phone |
|---|---|---|
| `x_YYYY-MM-DD` | `{v:1,date,day:int,title:String,ex:{"<slot>":{at:ms,ar,en,alt:int}},at:ms,upd:ms,deleted?:ms}` | read, write |
| `w_YYYY-MM-DD` | `{kg:double (1 decimal),at:ms}` | read, write |
| `goal` | `{stepsT,proteinT,kcalT,waist0,waistT,chest0,...}` keep unknown keys | read, write proteinT and kcalT only |
| `prefs` | `{alts:{"<day>-<slot>":int 0..2}}` keep unknown keys | read, write |
| `active` | legacy running session `{startedAt,day,...}` | read only (show note) |
| `s_<b36 ms>` | legacy finished session `{day,title,start,end,date,items:[{slot,m,ar,en,alt,sets:[...]}],sets,planned}` | read only |
| `d_*`, `m_*` | quests, measurements | ignored |

### logs (op: apply, never pulled)
id `YYYY-MM-DD`. Phone sends only `[{p:["date"],set:d},{p:["gym"],set:true|false}]`.

### fin (op: apply; del)
id `"f"+b36(ms)`. `{name,type,amount:num,cur:"EGP"|"USD"|"EUR"|"USDT",dir:"out",rep:0|1|3|6|12,repDays:int,lastPaid:date|"",next:date|"",acct:id|"",excl:bool,at:ms,done?:true}`.

### finlog (op: apply; del)
id `"l"+b36(ms)` (manual) or `"l"+b36(ms)+rnd(3)` (auto from Last paid). `{date,name,type,amount:num,amount2?:num,cur,dir:"in"|"out",acct,at:ms,items?:[{n,a:num,a2?:num,d?:date}],dateTo?:date,excl?:true,item?:finId,auto?:true}`.

### buy (op: apply; del)
id `"b"+b36(ms)`. `{name,price:num,pri:1|2,at:ms,done?:true,doneAt?:date}`.

### acct (op: apply; del)
id `"a"+b36(ms)`. `{name,kind,cur,bal:num,asOf:ms}`.

### settings (op: set, whole doc merged with the local copy)
- `finance`: `{cur,budget,rate,since,at:ms}`.
- `prefs`: `{chart:bool,at:ms,...other keys kept}`.

### notes (op: set, new docs only)
id `b36(ms)+rnd(6)`. `{text,type:"idea",status:"inbox",created:ms,date:today,review:nextFriday(today),n:0}`. `nextFriday(d)` = first Friday strictly after d.

### voice (op: set, new docs only)
id `"t"+b36(ms)`. `{date:today,at:ms,kind:"reflection"|"insight"|"task"|"linkedin",secs:0,text}`.

---------------------------------------------------------------------
## 4. Local store (P/lib/data/db.dart, sqflite, file `phone.db`)

```
CREATE TABLE docs(col TEXT NOT NULL, id TEXT NOT NULL, data TEXT NOT NULL, updated_at TEXT, PRIMARY KEY(col,id));
CREATE TABLE outbox(seq INTEGER PRIMARY KEY AUTOINCREMENT, uid TEXT NOT NULL, op TEXT NOT NULL, col TEXT NOT NULL, id TEXT NOT NULL,
  body TEXT, status TEXT NOT NULL DEFAULT 'pending', tries INTEGER NOT NULL DEFAULT 0, next_at INTEGER NOT NULL DEFAULT 0,
  last_error TEXT, created_at INTEGER NOT NULL);
CREATE TABLE meta(k TEXT PRIMARY KEY, v TEXT);
```
- `op` is `set | apply | del`. `body` is JSON: the doc for set, the ops list for apply, null for del.
- `status` is `pending | held`. Rows are deleted only after the server accepted them.
- meta keys: `uid`, `cursor` (max server updated_at seen), `last_full` (ms), `finhide` ("1"/"0"), `fx` (JSON `{r,rates:{USD,EGP,EUR,USDT},t,usdt}`).
- The UI reads only the `docs` table (through an in-memory map per col loaded at start and kept in step on every write and pull). Opening never waits for the network.

---------------------------------------------------------------------
## 5. Sync rules (P/lib/data/store.dart and sync.dart)

Write path, `Store.write(col,id,newDoc)`, `Store.remove(col,id)`:
1. Read `old` = local doc or null.
2. Update the `docs` table and the memory map at once, notify listeners.
3. Enqueue: SAFE col (`logs, fin, finlog, buy, acct`): ops = `diffObj(old ?? {}, newDoc)`; if ops is empty, enqueue nothing; else op `apply`. Other cols: op `set` with the whole doc. Remove: op `del`, local row deleted.
4. Special: `Store.patchLog(date, gym)` enqueues `apply` on `logs/<date>` with the two ops of section 3 and does not touch the local `docs` table.
5. Coalesce only with the last outbox row (highest seq) when it is `pending`, not in flight, and same `col,id,op`: `set` replaces body; `apply` appends the new ops to the old list. Otherwise insert a new row.

Push loop:
- Runs when: after each enqueue, on connectivity change to online, on app resume, every 15 s while in foreground and outbox has pending rows.
- Only when signed in and `outbox.uid == current uid`. Rows of another uid stay `held` forever (never pushed, never deleted).
- FIFO by seq, one at a time, only rows with `status='pending'` and `next_at <= now`.
- Success: delete the row.
- Transient error: `tries++`, `next_at = now + min(300, 2^tries) s`, stop the loop until next trigger. Transient = no network (SocketException, TimeoutException, http ClientException), HTTP 0/408/429/5xx, Postgres codes starting `08`, `57`, `53`, PostgREST `PGRST3*`, and 401 JWT expired (call `auth.refreshSession()` first, then retry).
- doc_apply missing (`PGRST202` or `42883`, or message mentions doc_apply and "not find|does not exist|schema cache"): run slowMerge (port of syncsafe.js lines 42-47): select the server doc; if none, upsert `applyOps({},ops)`; else compute top level patch of changed keys (removed keys become null) and call doc_update. Count as success.
- Any other error: `status='held'`, `last_error=<message>`, continue with the next row. Held rows are retried only by the user (sync sheet, `Retry` sets status back to pending, tries 0).
- A row is never dropped.

Pull:
- Incremental on open (after the first frame), on resume, every 5 min in foreground: `since = cursor - 5 min` (or epoch when no cursor). Page by 1000 until a short page. Plus the settings query.
- Full: on first sign in, when `now - last_full > 24 h`, and on pull to refresh. After a full pull of a col, local docs of that col missing on the server are removed, except docs with outbox rows.
- For every received row: if any outbox row (pending or held) has the same `col,id`, skip it. Else write it to `docs` and memory. `cursor = max(cursor, row.updated_at)`.
- Realtime INSERT/UPDATE: same rule as pull rows (only SCOPE cols and settings finance/prefs). DELETE: remove locally unless the doc has outbox rows.

Sync chip (header, right side, text only, copy from orig.html lines 1683-1688):
- Offline: `Offline` or `Offline: N change(s) waiting` (singular `change` when N is 1).
- Online with pending rows older than 5 s: `Syncing N change(s)`.
- Held rows > 0: `N change(s) could not sync`; tap opens a sheet listing col/id, last_error and a `Retry` button.
- After the outbox drains from non-empty: toast `All changes synced`.

Auth:
- Login screen: email field, password field, `Sign in` button, message line. Copy: wrong login `That email or password didn't work.`; offline `You're offline. Sign in once while online, then it works offline.`. No sign up on the phone.
- Open: if a stored session exists, show the app at once from the local store; refresh in the background. If refresh fails online with a non-network auth error, show the bar `Signed out. Tap to sign in again. Your offline changes stay on this device.`; tap opens the login screen. The outbox is never cleared.
- Sign in as a different uid than meta `uid`: clear `docs` and the cursor, keep the outbox (old rows stay held), set meta `uid`.

---------------------------------------------------------------------
## 6. Gym rules (P/lib/domain/gym.dart, pure Dart)

Program: `assets/gym.json` = `{"GYM":[...], "MUSC":{...}, "GYM_RULES":[[k,v],...]}` exported from the web build (section 9 and F1). Index = day number stored in docs (0..11). GYM[i].sl is null for rest days.

Constants:
- `IDX = [7, 8, 9, 10, 11]` (pos 0..4). `posOf(idx) = IDX.indexOf(idx)` (-1 for old days 0..6).
- Training weekday per pos (Dart `DateTime.weekday`, Mon=1 ... Sun=7): pos0 Sat=6, pos1 Wed=3, pos2 Thu=4, pos3 Fri=5. Rest: Sun=7, Mon=1, Tue=2. Pos 4 (extra) has no weekday.
- Week starts Saturday: `weekStart(d)` = d moved back to the nearest Saturday (same day if Saturday).
- Strip labels: `السبت`, `الأربع`, `الخميس`, `الجمعة`, `إضافي` (= GYM[idx].t).

Functions (port of module35/module36 plus Round 2):
- `tickDoc(d)` = gym `x_d` if it exists and has no `deleted`, else null. `nTicks(x)` = number of keys of x.ex (0 for null).
- `sessions()`: (a) gym `s_*` docs with `start`; (b) for every non deleted `x_*` with nTicks>0, date not among (a) dates, and GYM[day].sl != null: `{id,day,title:x.title ?? GYM[day].f,start:x.at ?? (date 18:00 local ms),date,items:[{slot,ar,en,alt}] for ticked slots,sets:nTicks,planned:GYM[day].sl.length,ticks:true}`. Sort by start, newest first.
- `week(d)`: for pos 0..4: `rec` = first session dated in [weekStart(d), weekStart(d)+6] with posOf(day)==pos; `state` = none if no rec; done if rec is not ticks; done if rec.sets >= rec.planned; else part.
- `next(d)`: if tickDoc(d) has ticks and posOf(day)>=0 return that pos; if weekday(d) is a training weekday return its pos; else first pos in 0..3 whose state is not done; if none, 0.
- `altIdx(idx,slot)` = gym prefs.alts["idx-slot"] ?? 0. `exOf(idx,slot)` = GYM[idx].sl[slot].ex[altIdx].
- `tick(pos,slot)` (today only): idx=IDX[pos]; cur=tickDoc(today). If nTicks(cur)>0 and cur.day!=idx: toast `النهارده متسجل {GYM[cur.day].f}`, return null. Toggle key String(slot): remove, or add `{at:ms,ar,en,alt}` from exOf. New doc = `{...cur, v:1, date:today, day:idx, title:GYM[idx].f, ex, at:cur?.at ?? ms, upd:ms}`; `Store.write('gym','x_'+today,doc)`. If nTicks went 0 to 1: `Store.patchLog(today,true)`. If it went 1 to 0 and no non-tick session today: `Store.patchLog(today,false)`. Haptic `HapticFeedback.lightImpact()`. Return the doc.
- `chooseAlt(idx,slot,j)`: `Store.write('gym','prefs',{...prefs, alts:{...prefs.alts, "idx-slot": j}})`.
- Food line: `P = goal.proteinT ?? 190`; text `اليوم: بروتين {P} جرام · {K}` where K = `{goal.kcalT} سعرة` if set, else `2400 لـ 2500 سعرة`.
- Save goal: `Store.write('gym','goal',{...goal, proteinT:int or null, kcalT:int or null})`.
- Body weight: list of `w_*` with kg>0 sorted by date. Sheet default = today's kg, else last kg, else 70. Steps -1, -0.1, +0.1, +1, round to 1 decimal, min 20. Save `Store.write('gym','w_'+date,{kg,at:ms})`, toast `اتسجّل {kg} كجم`.

---------------------------------------------------------------------
## 7. Money rules (P/lib/domain/money.dart, pure Dart; port names 1:1)

Port these web functions with the same names and the same math: `repLabel, finShift, addDays, addMonths, daysTo, money, finTypes, payItem, finSyncLog, dueList, fxRate, perUSD, conv, logParts, parseAmt, amtTxt, shortD, accBal, accTotal, toBase, isRec, finKind, monthKey, finStats`, and the month loop of `finChart` as `chartData()`.
Details that must match:
- `money(n,c)`: hidden gives `••••••`; number with grouping and at most 2 decimals (`NumberFormat('#,##0.##','en')`); USD `$`+s, EUR `€`+s, else s+` `+c.
- FX: fetch `https://open.er-api.com/v6/latest/USD` and `https://api.coingecko.com/api/v3/simple/price?ids=tether&vs_currencies=usd` when meta `fx` is missing or older than 3 h; accept only if 1 < EGP < 1000; USDT rate `1/t` only if 0.8 < t < 1.2 else 1. Store in meta `fx`. Offline legend text `Rates unavailable offline`.
- `payItem(id)`: new finlog `l+b36` with `{date:today,name,type,amount,cur,dir,item:id,acct,excl,at}`; then fin: recurring gives `next` moved by repDays days or rep months from `base` (base = next if next<=today, else next, else today), `lastPaid:today`; one time gives `lastPaid:today, done:true`. Toast `{name} logged as paid`.
- Chart visible = settings/prefs.chart (bool) else false. Toggle writes settings/prefs `{...prefs, chart:v, at:ms}`.
- Hide amounts = meta `finhide`, local only.

Screens (copy text exactly from the web lines listed in the header):
- Hero: eye toggle, "Your budget: all accounts now" total (or "Add your bank accounts to start" and `--`), approx other currency, "Bottom line" sentence, chart (6 months, tap a month for details) and legend only when chart is on, toggle button `Chart` / `Hide chart`.
- Cards row: `Upcoming`, `History`, `Accounts`, `More` (More sheet lists `Payments`, `To buy` only).
- Add button bottom right, text `Add` (no icon). Add sheet: 5 options with the web titles and subtitles.
- Sheets: Accounts (EGP/USD switch writes settings/finance cur), Account form (name, type, currency, balance now; Save, Delete), Payment form (payForm), Money in/out form with Split into items (moneyForm), To buy form and list, Upcoming (Paid button), Payments (category chips), History (This month / All time, category bars, chips, tap a row to edit).
- Gesture rule: deleting a row in History and To buy is a swipe (Dismissible, end to start) with a 5 s undo bar `Deleted` / `Undo`. The web trash buttons become swipes. Reordering does not exist in Money.

---------------------------------------------------------------------
## 8. Capture bar (P/lib/ui/capture_bar.dart)

- One row on top of both tabs: text field (placeholder `Capture a thought`, direction auto), `Add` button.
- Enter or `Add` saves; empty text does nothing.
- Default kind Idea: write `notes/<b36(ms)+rnd(6)>` (section 3), toast `Idea captured. Back to your day`.
- Hold `Add` (long press 500 ms): sheet `Save as` with 5 rows `Idea, Reflection, Insight, Task note, LinkedIn`; picking one saves the current text with that kind and closes. Non idea kinds write `voice/t<b36(ms)>` (kind values reflection, insight, task, linkedin), toast `Saved`. The kind resets to Idea after every save.
- No voice recording, no War or Focus timer line.

---------------------------------------------------------------------
## 9. Web dependency (Round 2 of PLAN_33_35.md must include these before F1 step 6)

Builder adds to Round 2 module65.js (A/module65.js) before it is published:
1. A fifth push after Lower B: `GYM[11] = {t:"إضافي", f:"يوم إضافي (اختياري)", g:"كتف وذراع وبطن، في يوم راحة لو عندك طاقة", sl:[GYM[3].sl[3], GYM[1].sl[2], GYM[1].sl[3], GYM[0].sl[4], GYM[4].sl[4], GYM[5].sl[4]]}`. Guard: push only while `GYM.length===11`. Web week strip stays 4 buttons; G4_IDX stays [7,8,9,10].
2. Defaults: `const G4_PROT=190, G4_KCAL=[2400,2500];` replace `G4_KCAL=null`. Wrap `gProteinT` to return `gGoal().proteinT||G4_PROT`. g4Target text: K = `g.kcalT ? g.kcalT+" سعرة" : G4_KCAL[0]+" لـ "+G4_KCAL[1]+" سعرة"`. g4Edit kcal input value `String(g.kcalT||"")`.
3. Export hook: in `window.__g4` add `export:()=>JSON.stringify({GYM,MUSC,GYM_RULES})`.
4. r96 assertion 4 becomes: `.g4-target` text contains `بروتين 190 جرام` and `2400 لـ 2500 سعرة`.

---------------------------------------------------------------------
## 10. Theme (P/lib/ui/theme.dart)

Dark only. Colors from orig.html lines 20-21: bg #0F1115, surface #171A20, ink #ECEEF2, muted #9AA1AE, line #2A2F38, accent #FF7A3D, accentSoft #3A2118, good #51CF66, goodSoft #16301C, warn #F2B740, bad #FF6B6B, badSoft #3A1818.
- Glass card: `ClipRRect(radius 14)` + `BackdropFilter(ImageFilter.blur(sigmaX:16,sigmaY:16))` + fill surface at 82% opacity + 1 px `line` border. Sheets: radius 14 top corners, same glass, grab handle 36x4 muted.
- Fonts bundled in `assets/fonts/` (OFL, from github.com/google/fonts): IBMPlexSans (400,500,600), IBMPlexSansArabic (400,500,600,700), BricolageGrotesque (700). Body = IBM Plex Sans with IBM Plex Sans Arabic fallback; headings = Bricolage Grotesque with Arabic fallback.
- Tap targets at least 44 px. Hold = 500 ms. No Move up/down buttons anywhere.

---------------------------------------------------------------------
## 11. Files

```
P/lib/main.dart            app start: open db, load memory maps, runApp, then start sync
P/lib/config.dart          sbUrl, sbKey
P/lib/data/db.dart         open/migrate sqflite, Doc and OutboxRow models
P/lib/data/ops.dart        eq, keyFn, arrDiff, diffObj, applyOps (port of syncsafe.js 12-29)
P/lib/data/remote.dart     abstract Remote + SupabaseRemote + RemoteError{transient,code,message}
P/lib/data/store.dart      Store: memory maps, write, remove, patchLog, listeners (ChangeNotifier)
P/lib/data/sync.dart       SyncEngine: push loop, pull, full, realtime, chip state
P/lib/domain/dates.dart    iso, parseIso, addDays, addMonths, weekStart, nextFriday, b36, rnd
P/lib/domain/gym.dart      section 6
P/lib/domain/money.dart    section 7
P/lib/ui/theme.dart, glass.dart, sheet.dart (showGlassSheet), toast.dart (toast + undo bar)
P/lib/ui/login.dart, shell.dart (header with sync chip, capture bar, PageView with 2 tabs, bottom tab bar)
P/lib/ui/gym_screen.dart, gym_sheets.dart, money_screen.dart, money_sheets.dart, capture_bar.dart
P/assets/gym.json, P/assets/fonts/*.ttf
P/tool/export_gym.js       copy of A/v3/export_gym.js
P/test/*.dart              see rounds
```
Riverpod: one `ProviderScope`; providers `storeProvider` (ChangeNotifierProvider<Store>), `syncProvider` (ChangeNotifierProvider<SyncEngine>), `gymProgramProvider` (FutureProvider loading gym.json once). Domain functions take plain maps and a `DateTime now` so tests need no Flutter and no real clock.

---------------------------------------------------------------------
## F1. Skeleton, theme, login, local db, program export   (builder; runner for steps 4, 6 and 9)

1. P/pubspec.yaml: description `Gym, Money and Capture on the phone`. Keep `flutter`, `material_ui`, `cupertino_icons`. Add with `flutter pub add`: `supabase_flutter sqflite path path_provider flutter_riverpod connectivity_plus wakelock_plus intl url_launcher`; dev: `flutter pub add --dev sqflite_common_ffi`. Add `assets: [assets/gym.json]` and the `fonts:` block of section 10.
2. P/android/app/src/main/AndroidManifest.xml: add `<uses-permission android:name="android.permission.INTERNET"/>`. Application label `Board`.
3. P/.gitignore: add `android/key.properties`, `*.jks`, `*.keystore`.
4. Runner: download the font ttf files of section 10 from github.com/google/fonts (ofl/ibmplexsans, ofl/ibmplexsansarabic, ofl/bricolagegrotesque) into P/assets/fonts/ with their OFL.txt.
5. Builder: write lib/config.dart, lib/domain/dates.dart, lib/data/db.dart (schema of section 4, version 1), lib/ui/theme.dart, glass.dart, sheet.dart, toast.dart, login.dart, shell.dart with two placeholder tabs showing `Gym` and `Money` headings, main.dart. Delete the counter demo and P/test/widget_test.dart.
6. Runner, after Round 2 (with section 9) is built in A: write A/v3/export_gym.js:
   `const {openp,run}=require('./h.js');const fs=require('fs');run(async b=>{const pg=await openp(b,390,{when:'2026-12-05T10:00:00'});const s=await pg.evaluate("window.__g4&&__g4.export?__g4.export():''");if(!s){console.log('FAIL no __g4.export');process.exitCode=1;return;}const j=JSON.parse(s);console.log((j.GYM.length===12?'PASS':'FAIL')+' GYM length '+j.GYM.length);fs.writeFileSync('/home/user/ahmedfetyan/phone/assets/gym.json',s);});`
   Run `cd A && MOCKDATA=A/cut/real.json node v3/export_gym.js`. Copy the script to P/tool/export_gym.js. If `__g4.export` is missing, stop and report (Round 2 not built yet). Until then, F1 to F2 run without gym.json (asset line added in F3 if missing).
7. Builder, P/test/dates_test.dart:
   - `weekStart('2026-12-02')=='2026-11-28'`; `weekStart('2026-11-28')=='2026-11-28'`; `weekStart('2026-12-04')=='2026-11-28'`.
   - `addMonths('2026-01-31',1)=='2026-02-28'`; `addDays('2026-12-31',1)=='2027-01-01'`.
   - `nextFriday('2026-12-01')=='2026-12-04'`; `nextFriday('2026-12-04')=='2026-12-11'`.
   - `b36(1795241732000)` equals the output of `node -e "console.log((1795241732000).toString(36))"` (builder pastes the literal).
8. Builder, P/test/db_test.dart (sqflite_common_ffi, in-memory): open creates tables docs, outbox, meta; insert doc then read returns the same JSON; outbox seq increments by 1 per insert.
9. Builder, P/test/shell_test.dart: pump `App(signedIn:false)` and expect `find.text('Sign in')`; pump `App(signedIn:true)` with an empty store and expect `find.text('Gym')` and `find.text('Money')`.
10. Runner: commands at the end. Acceptance: tests pass, `flutter analyze` shows no errors, debug APK builds.

## F2. Sync engine   (builder; runner for step 1; architect review if a test fails twice)

1. Runner: RPC check SQL of section 2.
2. lib/data/ops.dart: port eq, keyFn, arrDiff, diffObj, applyOps exactly (syncsafe.js 12-29). Ops are `Map{p:List<String>, set?, del?:1, arr?:{add,chg,del,full}}`.
3. lib/data/remote.dart: abstract `Remote` with `upsert(col,id,data)`, `apply(col,id,ops)`, `update(col,id,patch)`, `getOne(col,id)`, `delete(col,id)`, `pull(cols,since,from)`, `pullSettings()`, `live()` Stream; `SupabaseRemote` implements it with the calls of section 2 and maps errors to `RemoteError` with the transient rule of section 5.
4. lib/data/store.dart and lib/data/sync.dart: section 5 exactly. SyncEngine takes `Remote`, db, `uid` getter and a `now()` function (for tests).
5. P/test/fake_remote.dart: in-memory server `Map<String,Map<String,dynamic>>` with switches `offline`, `failNext(code)`, `noApply` (throws PGRST202), counters per call, rows with updated_at.
6. P/test/ops_test.dart:
   - `applyOps({}, diffObj({}, {'a':1,'b':{'c':2}}))` equals `{'a':1,'b':{'c':2}}`.
   - array by id: diffObj of `{'l':[{'id':'x','v':1}]}` to `{'l':[{'id':'x','v':2},{'id':'y','v':1}]}` gives one `arr` op with chg length 1 and add length 1; applying it to the server copy `{'l':[{'id':'x','v':1},{'id':'z','v':9}]}` gives x with v 2, y, and z kept.
   - removed key: diffObj of `{'k':1}` to `{}` gives `[{'p':['k'],'del':1}]`.
   - `eq({'a':null},{})` is true.
7. P/test/sync_test.dart (fake remote, ffi db):
   - offline: 3 writes to `gym/x_2026-12-05` give 1 outbox row (coalesced), local doc equals the last write, remote has nothing.
   - back online, push: outbox empty, remote doc equals local.
   - apply coalescing: two writes to `fin/f1` give 1 apply row whose ops length is the sum of both.
   - no overwrite: pending row for `gym/prefs`, pull returns a different server `gym/prefs`; local keeps the pending value.
   - never drop: `failNext('23505')` makes the row held, row still present, the next row is pushed; Retry sets it pending and a later push succeeds.
   - transient: `failNext('08006')` keeps the row pending, tries 1, next_at = now + 2 s.
   - slowMerge: `noApply=true`, apply on existing `fin/f1` gives a remote doc equal to applyOps(server, ops) and exactly one `update` call.
   - full pull removes local `buy/b1` missing on the server, but keeps `buy/b2` that has a pending row.
   - other uid: a row with uid 'u1' while signed in as 'u2' is never pushed and stays in the outbox.
   - patchLog: `patchLog('2026-12-05',true)` enqueues apply on `logs/2026-12-05` with ops `[{'p':['date'],'set':'2026-12-05'},{'p':['gym'],'set':true}]` and creates no local docs row.
8. Acceptance: all tests pass.

## F3. Gym screen   (builder)

1. lib/domain/gym.dart: section 6 functions with plain map inputs (`Map gymDocs`, `program`, `DateTime now`).
2. lib/ui/gym_screen.dart, Directionality rtl, top to bottom:
   - Legacy note when gym/active.startedAt: muted line `فيه تمرين قديم شغال على الويب.`.
   - Week strip: 5 equal buttons (labels of section 6), current one filled accent, state done = good border, part = warn border. Tap selects pos. Swipe on the list: fling with dx>0 goes to pos+1, dx<0 to pos-1, clamped 0..4.
   - Head: `GYM[idx].f` title; chip `راحة النهارده` when the user has not picked a pos and today is Sun, Mon or Tue; goal line `GYM[idx].g`; food line button (section 6) that opens the goal sheet; weight button text `الوزن {kg}` (today's entry) or `سجّل الوزن`.
   - List: one row per slot: tick circle, Arabic name, English name (LTR, muted), `{s} × {r}` meta. Tap toggles (tick). Hold 500 ms opens the exercise sheet. Locked rows (another day ticked today) and past rows (this pos done earlier this week) show a toast instead: lock `النهارده متسجل {f}. شيل العلامات منه الأول.`, past `اليوم ده اتعمل قبل كده الأسبوع ده.`.
   - Foot: `{n} من {len}` and a note (`اليوم خلص` when full; `اتعمل {weekday}` for past, weekday names Mon..Sun `الاثنين الثلاثاء الأربعاء الخميس الجمعة السبت الأحد`; lock: `النهارده متسجل {f}`).
   - Rules: collapsible `قواعد التوقيت والسلامة` listing GYM_RULES.
3. lib/ui/gym_sheets.dart:
   - Exercise sheet (title = current Arabic name): `العضلة: {MUSC[m]} · {s} × {r}`, cue, two text links `صور الحركة` and `فيديو` (url_launcher, same Google image and YouTube search URLs as gLinks in orig.html 4948-4950), list of 3 alternatives with `(الأساسي)` after index 0, current one marked; tap chooses (chooseAlt) and closes.
   - Goal sheet `هدف الأكل اليومي`: two number fields `بروتين (جرام)` and `سعرات`, button `احفظ`, toast `اتحفظ`.
   - Weight sheet: steppers `−1`, `−.1`, `+.1`, `+1`, value field, date field (max today), hint `أحسن وقت: الصبح بعد الحمام وقبل الأكل، كل يوم بنفس الطريقة.`, button `احفظ الوزن`.
4. Wakelock on while the Gym tab is visible and today's tick doc is not full; off otherwise.
5. P/test/gym_test.dart (pure Dart, program read from assets/gym.json with dart:io, fake Store recording writes and patchLog calls):
   - `posOf(7)==0`, `posOf(11)==4`, `posOf(2)==-1`.
   - `next('2026-11-28')==0` (Sat); `next('2026-12-02')==1` (Wed); `next('2026-12-04')==3` (Fri).
   - `next('2026-12-01')==0` (Tue, nothing done that week).
   - with x_2026-11-28 full for day 7: `next('2026-11-30')==1` (Mon).
   - with x_2026-11-28 full for day 7: `next('2026-12-07')==0` (Mon of the next week).
   - tick at 2026-11-28 pos 0 slot 0 writes `x_2026-11-28` with day 7, title GYM[7].f, ex['0'].alt 0, and patchLog called once with true; a second tick on the same slot removes ex['0'] and patchLog is called with false.
   - tick pos 1 while today's x doc has day 7 ticks returns null and writes nothing.
   - week('2026-11-30') with x_2026-11-28 having 3 of 7 ticks: pos0 state part; with 7 of 7: done; pos4 none.
   - an old x doc `{v:1,date:'2026-11-25',day:0,title:'صدر وكتف وتراي',ex:{'0':{at:1,ar:'a',en:'b',alt:0}},at:1,upd:1}` appears in sessions() and is never written.
   - food line: goal {} gives `اليوم: بروتين 190 جرام · 2400 لـ 2500 سعرة`; goal {proteinT:200,kcalT:2450} gives `اليوم: بروتين 200 جرام · 2450 سعرة`.
   - MOCKDATA (skip if the env var is missing): load real.json `gym`, run sessions() and week(today) without exceptions; jsonEncode of every x_ doc is equal before and after.
6. P/test/gym_widget_test.dart: pump GymScreen with a fake store and clock 2026-11-28 10:00: 5 strip buttons; the first is current; row count == GYM[7].sl.length; tap row 0 makes it ticked and the foot shows `1 من 7` (use the real length); long press row 2 shows 3 alternative rows; tap strip button 5 shows title `يوم إضافي (اختياري)`.

## F4. Money screen   (builder)

1. lib/domain/money.dart: section 7 functions, pure Dart; inputs are the maps FIN, FLOG, BUY, ACC, settings and fx, plus `DateTime now`.
2. lib/ui/money_screen.dart and money_sheets.dart: section 7 screens, LTR.
3. P/test/money_test.dart:
   - `parseAmt('1000-2000')` gives a 1000, b 2000; `parseAmt('1,500')` gives a 1500, b null.
   - `finShift('2026-12-01',1,0,1)=='2027-01-01'`; `finShift('2026-12-01',0,10,-1)=='2026-11-21'`.
   - `money(1234.5,'USD')=='$1,234.5'`; `money(10,'EGP')=='10 EGP'`; with hide on `money(10,'EGP')=='•••••• EGP'` (web keeps the currency suffix).
   - conv with fx `{rates:{USD:1,EGP:50}}`: `conv(100,'USD','EGP')==5000`; conv to `'XYZ'` gives null.
   - accBal: account `{bal:1000,cur:'EGP',asOf:T}`, finlog out 200 EGP at T+1 dated today gives 800; the same finlog with excl gives 1000; a finlog with at<=T and no item dates is ignored.
   - payItem on recurring `{rep:1,next:'2026-12-01'}` at 2026-12-01 writes a finlog with item = id, and fin next `'2027-01-01'`, lastPaid `'2026-12-01'`; a one time fin gets done true.
   - dueList excludes done items and dir in; sorted by days ascending.
   - finStats on MOCKDATA (skip if the env var is missing) gives finite numbers and the outbox count is unchanged.
4. P/test/money_widget_test.dart: fake data of 2 accounts, 1 due item in 2 days, 2 logs this month: hero shows `Your budget: all accounts now`; cards show `Upcoming`, `History`, `Accounts`, `More`; tap `Add` shows 5 options; tap `Money out`, enter What `Lunch`, Amount `150`, tap `Log`: store has a new finlog with dir out and amount 150 and the outbox has one apply row for it; the History sheet shows `Lunch`; swiping it end to start shows `Undo`.

## F5. Capture bar   (builder)

1. lib/ui/capture_bar.dart: section 8. Add it to shell.dart above the PageView.
2. P/test/capture_test.dart:
   - enter `Call the bank`, tap `Add`: store has 1 new `notes` doc with type idea, status inbox, review == nextFriday(today), n 0; the outbox has op set for it; the field is cleared.
   - empty text, tap `Add`: no write.
   - long press `Add` shows 5 rows; tap `Reflection` writes `voice/t...` with kind reflection and secs 0; the next plain `Add` writes an idea again.

## F6. Release, device check, retire module33   (runner; builder for steps 4-5; architect reviews)

1. Runner: `keytool -genkeypair -v -keystore /root/.keys/board-release.jks -alias board -keyalg RSA -keysize 2048 -validity 10000` (generated passwords saved only in /root/.keys/key.txt and handed to Ahmed for his password manager). Write P/android/key.properties (gitignored) and the release signingConfigs block in P/android/app/build.gradle.kts reading it.
2. Runner: `flutter build apk --release --split-per-abi`; upload `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk` to a private Google Drive folder `Board phone app`; give Ahmed the link.
3. Device checklist for Ahmed (in the summary to him): install; sign in once online; airplane mode on; reopen: Gym shows in under 1 s; tick 2 exercises; log weight; add a Money out; capture an idea; airplane mode off: the chip shows `Syncing`, then disappears; on the web the ticks, weight, money entry and idea are there.
4. After his confirmation, inside the edit queue window, builder writes A/module66.js:
   ```
   // r66 phone app replaces the simple phone layout (item 35). Layout off, sb-m33 key and data untouched.
   {const _on=m33on;m33on=function(){return !!window.__m33keep&&_on();};}
   try{const r=document.getElementById("m33Row");if(r)r.hidden=true;}catch(e){}
   setTimeout(()=>{try{render();}catch(e){}},0);
   ```
   A/build.py: append module66.js after module65.js (same style as Round 2 step 4). A/v3/h.js line 18: add `if(o.m33)await pg.addInitScript("window.__m33keep=1");` so the existing m33 tests keep their layout.
5. Builder: A/v3/r98.js (pattern of r95.js): openp at 390 without m33, then assert `document.body.classList.contains('m33')===false`; `#m33Bar` absent; `#m33Row` hidden or absent; `localStorage.getItem('sb-m33')` equals the value set before load; `pg.errs.length===0`. Runner: `cd A && python3 build.py && node --check main.js`, then `for t in r98 r63 r73 r74 r77 r83; do MOCKDATA=A/cut/real.json node v3/$t.js; done`, then the full suite per hub/app.md, then publish per hub/app.md. Rollback: delete the new version rows in app_code.
6. Runner: R/hub/app.md: replace the "Phone layout (module33)" line with `Phone: Flutter app in phone/ (Gym, Money, Capture). module33 off since <date> by module66 (hidden, data untouched).` Add a HANDOFF line with APK version, Drive folder name and web version.

---------------------------------------------------------------------
## Commands (every round)

```
. /opt/sdk/env.sh
cd /home/user/ahmedfetyan/phone && flutter pub get && flutter analyze && \
  MOCKDATA=/tmp/claude-0/-home-user-ahmedfetyan/a43a4871-81e3-5037-9abb-260f84a9877e/scratchpad/pickerfix/app/cut/real.json flutter test && \
  flutter build apk --debug
```
Single test: `MOCKDATA=<same path> flutter test test/gym_test.dart`.
Commit after each round (round name in the message, plus the session attribution lines):
```
cd /home/user/ahmedfetyan && git add phone ':!phone/build' ':!phone/.dart_tool' && git commit -m "Phone app <round>: <what>"
```

---------------------------------------------------------------------
## Open questions (need Ahmed)
1. In-app update notice: may the phone read one new doc `phone/release` `{version, url}` (written by the runner at each release)? Without it, updates come as a new link from us.
2. My details (encrypted vault) stays web only. Say if you need it on the phone.
