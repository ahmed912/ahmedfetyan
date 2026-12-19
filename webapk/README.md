# Board APK (19 Dec)
Android WebView app that runs the board shell (app/site + supabase-js 2.45.4 UMD) from bundled assets, then loads the live app from app_code. New board publishes need no new APK.
Build: copy app/site/{index.html,boot.js,config.js,manifest.webmanifest,sw.js} and supabase.js into app/src/main/assets/site, then KS=<keystore> KSP=<pass> gradle assembleRelease (Gradle 8.14.3, SDK 34).
Package com.sprint.board. The old Flutter app (phone/) is retired by his choice.
## Updates (1.1, 19 Dec)
- App checks table public.board_release on resume; a higher version_code shows an "Update to x" pill that opens the APK link.
- Release: bump versionCode, build, temp anon insert policy on storage.objects for that one file name in bucket apk, upload, drop policy, insert board_release row.
- Signing key: private table public.app_secrets (board_apk_keystore_b64, board_apk_keystore_pass, alias board). No anon access. Read it only through the database tools.
