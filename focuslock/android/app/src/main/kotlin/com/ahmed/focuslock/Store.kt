package com.ahmed.focuslock

import android.content.Context
import android.content.SharedPreferences
import android.os.SystemClock

object Store {
    fun prefs(c: Context): SharedPreferences {
        val d = if (c.isDeviceProtectedStorage) c else c.createDeviceProtectedStorageContext()
        return d.getSharedPreferences("focus", Context.MODE_PRIVATE)
    }

    fun isLocked(c: Context) = prefs(c).getBoolean("locked", false)
    fun packages(c: Context): List<String> =
        prefs(c).getString("pkgs", "")!!.split(",").filter { it.isNotEmpty() }
    fun endEpoch(c: Context) = prefs(c).getLong("end", 0L)

    fun begin(c: Context, durationMs: Long, pkgs: List<String>) {
        val now = System.currentTimeMillis()
        prefs(c).edit()
            .putBoolean("locked", true).putBoolean("done", false)
            .putLong("end", now + durationMs)
            .putLong("endElapsed", SystemClock.elapsedRealtime() + durationMs)
            .putLong("bootCount", bootId(c))
            .putLong("lastRemaining", durationMs)
            .putString("pkgs", pkgs.joinToString(","))
            .commit()
    }

    private fun bootId(c: Context): Long =
        android.provider.Settings.Global.getInt(c.contentResolver, android.provider.Settings.Global.BOOT_COUNT, 0).toLong()

    /** Same rule as remainingMs in lib/logic.dart. */
    fun remaining(c: Context): Long {
        val p = prefs(c)
        if (!p.getBoolean("locked", false)) return 0L
        val byClock = p.getLong("end", 0L) - System.currentTimeMillis()
        val sameBoot = p.getLong("bootCount", -1L) == bootId(c)
        val byElapsed = if (sameBoot) p.getLong("endElapsed", 0L) - SystemClock.elapsedRealtime() else byClock
        val last = p.getLong("lastRemaining", Long.MAX_VALUE)
        return minOf(maxOf(byClock, byElapsed), last).coerceAtLeast(0L)
    }

    fun tick(c: Context): Long {
        val r = remaining(c)
        prefs(c).edit().putLong("lastRemaining", r).apply()
        return r
    }

    fun end(c: Context) {
        prefs(c).edit().putBoolean("locked", false).putBoolean("done", true).commit()
    }

    fun ack(c: Context) { prefs(c).edit().putBoolean("done", false).apply() }
    fun isDone(c: Context) = prefs(c).getBoolean("done", false)
}
