# App
## Architecture
- Source in app/: orig.html plus module*.js, style*.css, build.py. Live build source is app/live/ (data files and secrets excluded).
- Build: python3 build.py && node --check main.js.
- Phone layout (module33): only Gym, Money and the Capture bar; Settings switch "Simple phone layout" restores the full layout per device.
- Four pages (module67, 10 Dec): Timer (default), Projects, Gym, Finance; Settings via the gear. Other pages are unreachable, their data is kept. Phone shows the same four tabs.
## Supabase
- Live app code is the table app_code, one version per publish. Data docs sit in the same project.
- Backups go to a Supabase backup table before any data change (e.g. kind pre-data-apply-20261114).
- Leftover TODO: drop temporary function public.apply_docs_tmp (its secret is deleted, unusable).
## Publish flow
- Build, gzip+base64 in 60000 char parts, fresh secret, migration enables upload_app_tmp2 with sha256(secret).
- Python POSTs the parts to /rest/v1/rpc/upload_app_tmp2 with the publishable key from app/site/config.js.
- Migration disables the function again, delete the secret, compare md5 of parts with string_agg md5 in app_code.
## Netlify shell
- app/site/: boot.js stores app and data in IndexedDB, sw.js v2. Deployed 19 Nov.
- Fallback: redeploy app/site/boot.prev.js and sw.prev.js (fix forward).
## Tests
- Playwright in v3/*.js, harness v3/h.js, data via MOCKDATA env.
- Run changed tests plus nearest; full suite before publish.
## Rollback
- Delete the newest version's rows in app_code. Latest live: 1797674475 Gym and Finance only, diet plan inside Gym (previous 1797671513).
- Data rollback: restore docs from the backup, or Settings > Undo task diet.
## Android updates (9 Dec)
- Phone app checks table public.app_release (version_code, version_name, url) on start and resume; newer code shows an update pill.
- APKs live in public Storage bucket apk (board-<version>.apk). Release: bump pubspec build number, build, temp anon insert policy on storage.objects for that one file name, upload, drop policy, insert app_release row.
- Live: 1.0.3 (code 4).
## Timer Log (9 Dec)
- Standalone app: https://ahmed-timer.netlify.app (source timer/, Netlify site ahmed-timer-log). Saves to Supabase table time_log via rpc tl_add (anon, upsert by id).
- Sheet "Time Log" (1T2zgDRhsZ3j8sl5W3H8UvEXneTBJWiqMsSYzkr8Qb8A) pulls Log!A2 =IMPORTDATA(edge function tl-csv with token). Needs "Allow access" once in the sheet.
- 19 Dec: WebView Board APK (webapk/) was a detour, not used. See Ninja section.
- 19 Dec: WebView Board APK (webapk/) was a detour, not used. See Ninja section.

## Ninja phone app (19 Dec) - the Flutter app in phone/ (package com.ahmed.phone)
- 1.1.1 live (app_release 2006): tabs Gym, Money, Diet. 1.1.1 adds daily habits card (fajr, craft, biz, market; col habits id h_<date>) with streaks in the report, and pick-from-gallery next to the camera. Name Ninja, ninja icon. Diet: 3 meals (or suhoor and iftar on fasting days, Mon and Thu default), camera photo plus notes, photos in private Storage bucket meals/<uid>/, docs col diet id m_<date>. Report button on Diet: week, month, 3 months, all, or exact dates; gym days, exercises, weight change, meals with photos.
- Old 1.0.3 key was lost, so 1.1.0 has a NEW key: one manual reinstall needed, then the in-app update pill works.
- Signing key: private table public.app_secrets (ninja_apk_keystore_b64, ninja_apk_keystore_pass, alias phone). Restore: base64 -d to phone.jks, write phone/android/key.properties (git-ignored).
- Build: Flutter 3.50.1, `flutter build apk --release --split-per-abi`, ship app-arm64-v8a (free plan storage cap 50 MB). Split versionCode = 2000 + build number (1.1.0+5 -> 2005).
- Release: temp anon insert policy on storage.objects for bucket apk and that one file name, upload, drop policy, insert app_release(version_code, version_name, url).
- WebView "Board" APK (webapk/, com.sprint.board) and table board_release were a detour; not used.

## Focus Lock app (19 Dec) - focuslock/ (package com.ahmed.focuslock, name Focus)
- 1.0.0 (code 2001): timer lock, up to 6 allowed apps plus dialer and keyboard, no early cancel. Device Owner + Lock Task (keeps the screen lock PIN), restrictions: safe boot, factory reset, date/time, add/remove user, uninstall. Fallback: accessibility + device admin (weaker). Plan: focuslock/PLAN.md.
- APK: https://nycgqujjlwwhomuuudnx.supabase.co/storage/v1/object/public/apk/focus-1.0.0.apk (no in-app update).
- Key: public.app_secrets focus_apk_keystore_b64, focus_apk_keystore_pass, alias focus.
- Device Owner setup: remove all accounts, USB debugging, `adb shell dpm set-device-owner com.ahmed.focuslock/.AdminReceiver`, add accounts back. Not tested on a device.
