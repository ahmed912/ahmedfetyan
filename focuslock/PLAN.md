# Focus Lock app (his request, 19 Dec)
Flutter, Android only, minSdk 28, package com.ahmed.focuslock, app name "Focus". Local only, no backend.
Run `. /opt/sdk/env.sh` before flutter (Flutter 3.50.1, Android SDK set there). Theme: calm dark, same colors as phone/lib/ui/theme.dart (bg 0xFF0F1115, surface 0xFF171A20, ink 0xFFECEEF2, muted 0xFF9AA1AE, line 0xFF2A2F38, accent 0xFFFF7A3D). Arabic UI, RTL. No em dashes.

## Goal
Lock the phone on a timer. While it runs only the 6 apps picked before start (plus this app and the phone dialer for emergency) can open. Normal mode returns only when the timer ends. No early cancel anywhere in the UI.

## Screens
1. Setup: duration (hours and minutes pickers), installed launchable apps list (icon + name, search box) with up to 6 selected, Start button, confirm dialog: `مش هتقدر تلغيه قبل ما الوقت يخلص. تبدأ؟`.
2. Locked: full screen countdown (hh:mm:ss), the 6 app icons as launch buttons, nothing else, no cancel.
3. Done: `الوقت خلص` and a button back to Setup.
4. Setup status (first run and from Setup): shows the mode.
   - Device Owner mode (strong): status line `الوضع القوي شغال`.
   - Not Device Owner: steps screen with the exact commands (copy buttons):
     1. شيل كل الحسابات من الإعدادات (Google وغيره) مؤقتًا.
     2. فعّل خيارات المطور و USB debugging.
     3. وصّل الفون بالكمبيوتر وشغّل: `adb shell dpm set-device-owner com.ahmed.focuslock/.AdminReceiver`
     4. رجّع الحسابات بعد كده.
   - Fallback mode button: request Accessibility service, Usage Access, Display over other apps, Device Admin, exact alarms, notifications, ignore battery optimizations. Plain warning: `الوضع ده أضعف: ممكن يتلغي لو الفون اشتغل في Safe mode.`

## Native (Kotlin, MethodChannel "focuslock")
- AdminReceiver (DeviceAdminReceiver) + res/xml/device_admin.xml.
- Device Owner path: setLockTaskPackages([self, chosen 6, default dialer]); setLockTaskFeatures(LOCK_TASK_FEATURE_NONE or only KEYGUARD); startLockTask() from MainActivity; MainActivity is also a HOME activity (category HOME + DEFAULT) so Home returns to it; addUserRestriction DISALLOW_SAFE_BOOT, DISALLOW_FACTORY_RESET, DISALLOW_CONFIG_DATE_TIME, DISALLOW_ADD_USER, DISALLOW_REMOVE_USER; setUninstallBlocked(self, true). Launching a chosen app from the locked screen keeps lock task (allowed packages). At unlock: stopLockTask, clear all restrictions, setUninstallBlocked false, clear lock task packages to empty, set persistent preferred home back (clearPackagePersistentPreferredActivities).
- Fallback path: AccessibilityService watches TYPE_WINDOW_STATE_CHANGED; if the foreground package is not allowed (self, 6 apps, dialer, systemui keyguard), bring MainActivity to front. Block Settings package unless allowed. Device Admin active to resist uninstall prompt.
- End time stored as absolute epoch ms (SharedPreferences, device protected storage so it reads before unlock after reboot). Remaining time uses SystemClock.elapsedRealtime anchored at start plus a boot counter check: on boot, remaining = endEpoch - now, but never less than (stored remaining at last tick). Save remaining every 30 s to defeat clock changes.
- Foreground service with ongoing notification countdown while locked.
- AlarmManager setExactAndAllowWhileIdle at end time -> receiver unlocks (works even inside one of the 6 apps): stopLockTask via activity, clear restrictions, show Done.
- BOOT_COMPLETED and LOCKED_BOOT_COMPLETED receiver (directBootAware): if still locked, start service and MainActivity and re-enter lock.
- Methods: isDeviceOwner, listApps (package, label, icon PNG bytes), start(durationMs, packages), state (locked, endEpoch, remaining, packages), launch(package), requestFallbackPermissions(kind).

## Release
- version 1.0.0+1. Signing via android/key.properties (git-ignored, never commit keys). Build `flutter build apk --release --split-per-abi`; ship arm64.
- Tests: Dart unit tests for remaining-time math and the 6 app cap; widget test that Locked screen has no cancel control. `flutter analyze` clean.
