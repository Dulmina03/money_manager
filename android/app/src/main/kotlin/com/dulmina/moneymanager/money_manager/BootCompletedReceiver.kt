package com.dulmina.moneymanager.money_manager

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log

/**
 * Re-arms reminder alarms after device reboot, app update, timezone change,
 * or system clock adjustments.
 * Uses the SharedPreferences schedule snapshot written by Flutter.
 */
class BootCompletedReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action ?: return
        val relevant = action == Intent.ACTION_BOOT_COMPLETED ||
            action == Intent.ACTION_MY_PACKAGE_REPLACED ||
            action == Intent.ACTION_TIMEZONE_CHANGED ||
            action == Intent.ACTION_TIME_CHANGED ||
            action == ReminderIds.ACTION_BOOT
        if (!relevant) return

        val pendingResult = goAsync()
        try {
            val count = ReminderScheduler(context).rescheduleAllFromStore()
            Log.i(TAG, "Rescheduled $count reminder alarm(s) after $action")
        } catch (error: Exception) {
            Log.e(TAG, "Failed to reschedule reminders after $action", error)
        } finally {
            pendingResult.finish()
        }
    }

    companion object {
        private const val TAG = "BootCompletedReceiver"
    }
}
