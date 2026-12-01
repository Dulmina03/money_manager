package com.dulmina.moneymanager.money_manager

import android.app.AlarmManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log

/**
 * Re-arms reminder alarms after device reboot, app update, timezone change,
 * system clock adjustments, or exact-alarm permission changes.
 * Uses the SharedPreferences schedule snapshot written by Flutter.
 */
class BootCompletedReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action ?: return
        val exactPermissionChanged =
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                action == AlarmManager.ACTION_SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED
        val relevant = action == Intent.ACTION_BOOT_COMPLETED ||
            action == Intent.ACTION_MY_PACKAGE_REPLACED ||
            action == Intent.ACTION_TIMEZONE_CHANGED ||
            action == Intent.ACTION_TIME_CHANGED ||
            action == ACTION_QUICKBOOT_POWERON ||
            action == ACTION_HTC_QUICKBOOT_POWERON ||
            exactPermissionChanged ||
            action == ReminderIds.ACTION_BOOT
        if (!relevant) return

        val recalculateRecurring =
            action == Intent.ACTION_TIMEZONE_CHANGED ||
                action == Intent.ACTION_TIME_CHANGED

        val pendingResult = goAsync()
        try {
            val count = ReminderScheduler(context).rescheduleAllFromStore(
                recalculateRecurring = recalculateRecurring,
                commitStore = true,
            )
            Log.i(TAG, "Rescheduled $count reminder alarm(s) after $action")
        } catch (error: Exception) {
            Log.e(TAG, "Failed to reschedule reminders after $action", error)
        } finally {
            pendingResult.finish()
        }
    }

    companion object {
        private const val TAG = "BootCompletedReceiver"
        private const val ACTION_QUICKBOOT_POWERON = "android.intent.action.QUICKBOOT_POWERON"
        private const val ACTION_HTC_QUICKBOOT_POWERON = "com.htc.intent.action.QUICKBOOT_POWERON"
    }
}
