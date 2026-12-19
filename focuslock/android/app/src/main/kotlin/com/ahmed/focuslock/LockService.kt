package com.ahmed.focuslock

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Handler
import android.os.IBinder
import android.os.Looper

class LockService : Service() {
    private val h = Handler(Looper.getMainLooper())
    private var n = 0
    private val loop = object : Runnable {
        override fun run() {
            val r = if (n++ % 30 == 0) Store.tick(this@LockService) else Store.remaining(this@LockService)
            if (!Store.isLocked(this@LockService)) { stopSelf(); return }
            if (r <= 0L) { Locker.unlock(this@LockService); return }
            getSystemService(NotificationManager::class.java).notify(7, build(r))
            h.postDelayed(this, 1000)
        }
    }

    private fun build(r: Long): Notification {
        val s = r / 1000
        val t = "%02d:%02d:%02d".format(s / 3600, s % 3600 / 60, s % 60)
        val pi = PendingIntent.getActivity(this, 0, Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE)
        return Notification.Builder(this, "focus")
            .setSmallIcon(android.R.drawable.ic_lock_idle_lock)
            .setContentTitle("Focus").setContentText(t)
            .setOngoing(true).setOnlyAlertOnce(true).setContentIntent(pi).build()
    }

    /** Guard without Accessibility: reads the foreground app from Usage Access and bounces it. */
    private var last = 0L
    private val guard = object : Runnable {
        override fun run() {
            val c = this@LockService
            if (!Store.isLocked(c)) return
            if (!Locker.isOwner(c)) try { check(c) } catch (_: Exception) {}
            h.postDelayed(this, 400)
        }
    }

    private fun check(c: android.content.Context) {
        val um = getSystemService(android.app.usage.UsageStatsManager::class.java) ?: return
        val now = System.currentTimeMillis()
        val ev = um.queryEvents(maxOf(last, now - 10_000), now)
        val e = android.app.usage.UsageEvents.Event()
        var top: String? = null
        while (ev.hasNextEvent()) {
            ev.getNextEvent(e)
            if (e.eventType == android.app.usage.UsageEvents.Event.ACTIVITY_RESUMED) { top = e.packageName; last = e.timeStamp }
        }
        val pkg = top ?: return
        if (pkg == "com.android.systemui" || pkg in Locker.allowed(c)) return
        startActivity(Intent(c, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT))
    }

    override fun onStartCommand(i: Intent?, f: Int, id: Int): Int {
        val nm = getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(NotificationChannel("focus", "Focus", NotificationManager.IMPORTANCE_LOW))
        if (android.os.Build.VERSION.SDK_INT >= 34) startForeground(7, build(Store.remaining(this)), ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        else startForeground(7, build(Store.remaining(this)))
        h.removeCallbacks(loop); h.post(loop)
        h.removeCallbacks(guard); h.post(guard)
        return START_STICKY
    }

    override fun onDestroy() { h.removeCallbacks(loop); h.removeCallbacks(guard); super.onDestroy() }
    override fun onBind(i: Intent?): IBinder? = null
}
