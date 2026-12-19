package com.ahmed.focuslock

import android.app.Activity
import android.app.admin.DevicePolicyManager
import android.app.AppOpsManager
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.net.Uri
import android.os.PowerManager
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.lang.ref.WeakReference

class MainActivity : FlutterActivity() {
    companion object { var instance: WeakReference<MainActivity>? = null }

    override fun onResume() {
        super.onResume()
        instance = WeakReference(this)
        if (Store.isLocked(this)) {
            if (Store.remaining(this) <= 0L) { Locker.unlock(this); return }
            if (Locker.isOwner(this)) {
                try { Locker.applyOwner(this); startLockTask() } catch (_: Exception) {}
            }
        } else {
            try { stopLockTask() } catch (_: Exception) {}
        }
    }

    private fun icon(pm: PackageManager, pkg: String): ByteArray {
        val d = pm.getApplicationIcon(pkg)
        val b = Bitmap.createBitmap(96, 96, Bitmap.Config.ARGB_8888)
        val c = Canvas(b); d.setBounds(0, 0, 96, 96); d.draw(c)
        val o = ByteArrayOutputStream(); b.compress(Bitmap.CompressFormat.PNG, 100, o)
        return o.toByteArray()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "focuslock").setMethodCallHandler { call, res ->
            try {
                when (call.method) {
                    "isDeviceOwner" -> res.success(Locker.isOwner(this))
                    "listApps" -> {
                        val pm = packageManager
                        Thread {
                            val out = try {
                                val q = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
                                pm.queryIntentActivities(q, 0)
                                    .map { it.activityInfo.packageName }.distinct()
                                    .filter { it != packageName }
                                    .mapNotNull { try { mapOf("package" to it, "label" to pm.getApplicationLabel(pm.getApplicationInfo(it, 0)).toString(), "icon" to (try { icon(pm, it) } catch (_: Exception) { ByteArray(0) })) } catch (_: Exception) { null } }
                                    .sortedBy { (it["label"] as String).lowercase() }
                            } catch (_: Exception) { emptyList() }
                            runOnUiThread { res.success(out) }
                        }.start()
                    }
                    "start" -> {
                        val ms = (call.argument<Number>("durationMs"))!!.toLong()
                        val pk = call.argument<List<String>>("packages")!!.take(6)
                        Locker.start(this, ms, pk)
                        res.success(true)
                    }
                    "state" -> {
                        val r = Store.remaining(this)
                        if (Store.isLocked(this) && r <= 0L) Locker.unlock(this)
                        res.success(mapOf(
                            "locked" to Store.isLocked(this), "done" to Store.isDone(this),
                            "endEpoch" to Store.endEpoch(this), "remaining" to r,
                            "packages" to Store.packages(this)))
                    }
                    "ack" -> { Store.ack(this); res.success(true) }
                    "dial" -> {
                        try { startActivity(Intent(Intent.ACTION_DIAL).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) } catch (_: Exception) {}
                        res.success(null)
                    }
                    "launch" -> {
                        val i = packageManager.getLaunchIntentForPackage(call.argument<String>("package")!!)
                        if (i != null && call.argument<String>("package") in Locker.allowed(this)) startActivity(i)
                        res.success(i != null)
                    }
                    "fallbackStatus" -> res.success(mapOf(
                        "accessibility" to (Settings.Secure.getString(contentResolver, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES)?.contains(packageName) == true),
                        "overlay" to Settings.canDrawOverlays(this),
                        "admin" to (getSystemService(DEVICE_POLICY_SERVICE) as DevicePolicyManager).isAdminActive(ComponentName(this, AdminReceiver::class.java)),
                        "battery" to (getSystemService(POWER_SERVICE) as PowerManager).isIgnoringBatteryOptimizations(packageName),
                        "alarms" to (android.os.Build.VERSION.SDK_INT < 31 || (getSystemService(ALARM_SERVICE) as android.app.AlarmManager).canScheduleExactAlarms()),
                        "notifications" to (getSystemService(NOTIFICATION_SERVICE) as android.app.NotificationManager).areNotificationsEnabled(),
                        "usage" to (getSystemService(APP_OPS_SERVICE) as AppOpsManager).unsafeCheckOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, android.os.Process.myUid(), packageName).let { it == AppOpsManager.MODE_ALLOWED },
                        "seen" to Store.prefs(this).getBoolean("permsSeen", false)))
                    "permsSeen" -> { Store.prefs(this).edit().putBoolean("permsSeen", true).apply(); res.success(true) }
                    "requestFallbackPermissions" -> {
                        val i = when (call.argument<String>("kind")) {
                            "accessibility" -> Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)
                            "usage" -> Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS)
                            "overlay" -> Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:$packageName"))
                            "admin" -> Intent(DevicePolicyManager.ACTION_ADD_DEVICE_ADMIN)
                                .putExtra(DevicePolicyManager.EXTRA_DEVICE_ADMIN, ComponentName(this, AdminReceiver::class.java))
                            "alarms" -> Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, Uri.parse("package:$packageName"))
                            "notifications" -> Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                            else -> Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:$packageName"))
                        }
                        startActivity(i)
                        res.success(true)
                    }
                    else -> res.notImplemented()
                }
            } catch (e: Exception) {
                res.error("native", e.message, null)
            }
        }
    }
}
