package com.ahmed.focuslock

import android.app.AlarmManager
import android.app.PendingIntent
import android.app.admin.DevicePolicyManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.UserManager
import android.telecom.TelecomManager

object Locker {
    private val restrictions = listOf(
        UserManager.DISALLOW_SAFE_BOOT,
        UserManager.DISALLOW_FACTORY_RESET,
        UserManager.DISALLOW_CONFIG_DATE_TIME,
        UserManager.DISALLOW_ADD_USER,
        UserManager.DISALLOW_REMOVE_USER,
    )

    private fun dpm(c: Context) = c.getSystemService(Context.DEVICE_POLICY_SERVICE) as DevicePolicyManager
    private fun admin(c: Context) = ComponentName(c, AdminReceiver::class.java)
    fun isOwner(c: Context) = dpm(c).isDeviceOwnerApp(c.packageName)
    fun dialer(c: Context): String? = (c.getSystemService(Context.TELECOM_SERVICE) as TelecomManager).defaultDialerPackage

    fun allowed(c: Context): Set<String> {
        val s = HashSet(Store.packages(c))
        s.add(c.packageName)
        dialer(c)?.let { s.add(it) }
        ime(c)?.let { s.add(it) }
        return s
    }

    /** Default keyboard: must stay usable inside the allowed apps. */
    fun ime(c: Context): String? = android.provider.Settings.Secure.getString(
        c.contentResolver, android.provider.Settings.Secure.DEFAULT_INPUT_METHOD)?.substringBefore('/')

    private fun homeFilter() = IntentFilter(Intent.ACTION_MAIN).apply {
        addCategory(Intent.CATEGORY_HOME)
        addCategory(Intent.CATEGORY_DEFAULT)
    }

    fun start(c: Context, durationMs: Long, pkgs: List<String>) {
        Store.begin(c, durationMs, pkgs)
        if (isOwner(c)) applyOwner(c)
        schedule(c)
        enter(c)
    }

    fun applyOwner(c: Context) {
        val d = dpm(c); val a = admin(c)
        d.setLockTaskPackages(a, allowed(c).toTypedArray())
        d.setLockTaskFeatures(a, DevicePolicyManager.LOCK_TASK_FEATURE_KEYGUARD) // keep his screen lock (PIN)
        restrictions.forEach { d.addUserRestriction(a, it) }
        d.setUninstallBlocked(a, c.packageName, true)
        d.addPersistentPreferredActivity(a, homeFilter(), ComponentName(c, MainActivity::class.java))
    }

    fun schedule(c: Context) {
        val am = c.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pi = PendingIntent.getBroadcast(
            c, 1, Intent(c, EndReceiver::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val at = System.currentTimeMillis() + Store.remaining(c)
        try {
            am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
        } catch (e: SecurityException) {
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
        }
    }

    fun enter(c: Context) {
        try { c.startForegroundService(Intent(c, LockService::class.java)) } catch (_: Exception) {}
        val i = Intent(c, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT)
        try { c.startActivity(i) } catch (_: Exception) {}
    }

    fun unlock(c: Context) {
        Store.end(c)
        MainActivity.instance?.get()?.runOnUiThread { try { MainActivity.instance?.get()?.stopLockTask() } catch (_: Exception) {} }
        if (isOwner(c)) {
            val d = dpm(c); val a = admin(c)
            try { restrictions.forEach { d.clearUserRestriction(a, it) } } catch (_: Exception) {}
            try { d.setUninstallBlocked(a, c.packageName, false) } catch (_: Exception) {}
            try { d.setLockTaskPackages(a, arrayOf()) } catch (_: Exception) {}
            try { d.clearPackagePersistentPreferredActivities(a, c.packageName) } catch (_: Exception) {}
        }
        c.stopService(Intent(c, LockService::class.java))
        val am = c.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        am.cancel(PendingIntent.getBroadcast(c, 1, Intent(c, EndReceiver::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE))
        val i = Intent(c, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT)
        try { c.startActivity(i) } catch (_: Exception) {}
    }
}
