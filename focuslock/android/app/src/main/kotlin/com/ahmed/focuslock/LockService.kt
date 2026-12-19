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

    override fun onStartCommand(i: Intent?, f: Int, id: Int): Int {
        val nm = getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(NotificationChannel("focus", "Focus", NotificationManager.IMPORTANCE_LOW))
        startForeground(7, build(Store.remaining(this)), ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        h.removeCallbacks(loop); h.post(loop)
        return START_STICKY
    }

    override fun onDestroy() { h.removeCallbacks(loop); super.onDestroy() }
    override fun onBind(i: Intent?): IBinder? = null
}
