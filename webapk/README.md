# Board APK (19 Dec)
Android WebView app that runs the board shell (app/site + supabase-js 2.45.4 UMD) from bundled assets, then loads the live app from app_code. New board publishes need no new APK.
Build: copy app/site/{index.html,boot.js,config.js,manifest.webmanifest,sw.js} and supabase.js into app/src/main/assets/site, then KS=<keystore> KSP=<pass> gradle assembleRelease (Gradle 8.14.3, SDK 34).
Package com.sprint.board. The old Flutter app (phone/) is retired by his choice.
