package com.ahmed.focuslock

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class BootReceiver : BroadcastReceiver() {
    override fun onReceive(c: Context, i: Intent?) {
        if (!Store.isLocked(c)) return
        if (Store.remaining(c) <= 0L) { Locker.unlock(c); return }
        if (Locker.isOwner(c)) Locker.applyOwner(c)
        Locker.schedule(c)
        Locker.enter(c)
    }
}
