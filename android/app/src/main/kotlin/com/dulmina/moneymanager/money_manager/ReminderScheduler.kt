package com.dulmina.moneymanager.money_manager

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log

/**
 * Schedules reminder alarms with exact-alarm preference and inexact fallback.
 *
 * Delivery is never guaranteed to be exact on every OEM / Doze policy.
 */
class ReminderScheduler(private val context: Context) {
    private val appContext = context.applicationContext
    private val alarmManager =
        appContext.getSystemService(Context.ALARM_SERVICE) as AlarmManager
    private val store = ReminderScheduleStore(appContext)

    fun schedule(
        reminderId: Int,
        categoryId: Int,
        title: String,
        message: String,
        triggerAtMillis: Long,
        hour: Int = 9,
        minute: Int = 0,
        recurrenceType: String = "daily",
        recurrenceJson: String = "{}",
        oneTimeAtMillis: Long? = null,
        commitStore: Boolean = false,
    ): Map<String, Any?> {
        cancel(reminderId, commitStore = commitStore)

        if (triggerAtMillis <= System.currentTimeMillis()) {
            store.remove(reminderId, commit = commitStore)
            return mapOf(
                "ok" to false,
                "exact" to false,
                "error" to "trigger_in_past",
            )
        }

        val schedule = ScheduledReminder(
            reminderId = reminderId,
            categoryId = categoryId,
            title = title,
            message = message,
            triggerAtMillis = triggerAtMillis,
            enabled = true,
            hour = hour,
            minute = minute,
            recurrenceType = recurrenceType,
            recurrenceJson = recurrenceJson,
            oneTimeAtMillis = oneTimeAtMillis,
        )
        store.upsert(schedule, commit = commitStore)

        val pending = createPendingIntent(schedule)
        val exactAllowed = canScheduleExactAlarms()
        var usedExact = false

        try {
            if (exactAllowed) {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    alarmManager.setExactAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP,
                        triggerAtMillis,
                        pending,
                    )
                } else {
                    @Suppress("DEPRECATION")
                    alarmManager.setExact(AlarmManager.RTC_WAKEUP, triggerAtMillis, pending)
                }
                usedExact = true
            } else {
                // Inexact fallback — OS may shift delivery under Doze / OEM policies.
                setInexactAllowWhileIdle(triggerAtMillis, pending)
            }
        } catch (security: SecurityException) {
            Log.w(TAG, "Exact alarm denied; falling back to inexact", security)
            setInexactAllowWhileIdle(triggerAtMillis, pending)
            usedExact = false
        }

        return mapOf(
            "ok" to true,
            "exact" to usedExact,
            "eventId" to ReminderIds.eventId(reminderId, triggerAtMillis),
            "triggerAtMillis" to triggerAtMillis,
        )
    }

    private fun setInexactAllowWhileIdle(triggerAtMillis: Long, pending: PendingIntent) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            alarmManager.setAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP,
                triggerAtMillis,
                pending,
            )
        } else {
            alarmManager.set(AlarmManager.RTC_WAKEUP, triggerAtMillis, pending)
        }
    }

    fun cancel(reminderId: Int, commitStore: Boolean = false) {
        val existing = store.readAll().firstOrNull { it.reminderId == reminderId }
        val pending = pendingIntentForCancel(reminderId, existing)
        if (pending != null) {
            alarmManager.cancel(pending)
            pending.cancel()
        }
        store.remove(reminderId, commit = commitStore)
    }

    fun cancelAll() {
        for (item in store.readAll()) {
            cancel(item.reminderId)
        }
        store.replaceAll(emptyList())
    }

    fun replaceAndRescheduleAll(schedules: List<ScheduledReminder>): Int {
        val incomingIds = schedules.filter { it.enabled }.map { it.reminderId }.toSet()
        for (existing in store.readAll()) {
            if (!incomingIds.contains(existing.reminderId)) {
                cancel(existing.reminderId)
            }
        }
        store.replaceAll(schedules, commit = true)
        return rescheduleAllFromStore(recalculateRecurring = false, commitStore = true)
    }

    fun rescheduleAllFromStore(
        recalculateRecurring: Boolean = false,
        commitStore: Boolean = true,
    ): Int {
        val allItems = store.readAll()
        var count = 0
        val now = System.currentTimeMillis()
        for (item in allItems) {
            if (!item.enabled) {
                cancel(item.reminderId, commitStore = commitStore)
                continue
            }

            var targetTrigger = item.triggerAtMillis
            val needsRecalc =
                targetTrigger <= now ||
                    (recalculateRecurring && item.recurrenceType != "oneTime")

            if (needsRecalc) {
                if (item.recurrenceType != "oneTime") {
                    val next = NativeRecurrence.nextTriggerMillis(
                        afterMillis = now,
                        hour = item.hour,
                        minute = item.minute,
                        recurrenceType = item.recurrenceType,
                        recurrenceJson = item.recurrenceJson,
                        oneTimeAtMillis = item.oneTimeAtMillis,
                    )
                    if (next != null && next > now) {
                        targetTrigger = next
                    } else {
                        cancel(item.reminderId, commitStore = commitStore)
                        continue
                    }
                } else {
                    // Expired one-time reminder — remove from store and ensure no alarm remains.
                    cancel(item.reminderId, commitStore = commitStore)
                    continue
                }
            }

            val result = schedule(
                reminderId = item.reminderId,
                categoryId = item.categoryId,
                title = item.title,
                message = item.message,
                triggerAtMillis = targetTrigger,
                hour = item.hour,
                minute = item.minute,
                recurrenceType = item.recurrenceType,
                recurrenceJson = item.recurrenceJson,
                oneTimeAtMillis = item.oneTimeAtMillis,
                commitStore = commitStore,
            )
            if (result["ok"] == true) {
                count += 1
            }
        }
        return count
    }

    fun canScheduleExactAlarms(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            alarmManager.canScheduleExactAlarms()
        } else {
            true
        }
    }

    private fun createPendingIntent(schedule: ScheduledReminder): PendingIntent {
        val intent = fireIntent(schedule)
        return PendingIntent.getBroadcast(
            appContext,
            ReminderIds.requestCodeFor(schedule.reminderId),
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or immutableFlag(),
        )
    }

    private fun pendingIntentForCancel(
        reminderId: Int,
        existing: ScheduledReminder?,
    ): PendingIntent? {
        val intent = if (existing != null) {
            fireIntent(existing)
        } else {
            Intent(appContext, ReminderAlarmReceiver::class.java).apply {
                action = ReminderIds.ACTION_FIRE
                putExtra(ReminderIds.EXTRA_REMINDER_ID, reminderId)
            }
        }
        return PendingIntent.getBroadcast(
            appContext,
            ReminderIds.requestCodeFor(reminderId),
            intent,
            PendingIntent.FLAG_NO_CREATE or immutableFlag(),
        )
    }

    private fun fireIntent(schedule: ScheduledReminder): Intent {
        return Intent(appContext, ReminderAlarmReceiver::class.java).apply {
            action = ReminderIds.ACTION_FIRE
            putExtra(ReminderIds.EXTRA_REMINDER_ID, schedule.reminderId)
            putExtra(ReminderIds.EXTRA_CATEGORY_ID, schedule.categoryId)
            putExtra(ReminderIds.EXTRA_TITLE, schedule.title)
            putExtra(ReminderIds.EXTRA_MESSAGE, schedule.message)
            putExtra(ReminderIds.EXTRA_TRIGGER_AT, schedule.triggerAtMillis)
            putExtra(
                ReminderIds.EXTRA_EVENT_ID,
                ReminderIds.eventId(schedule.reminderId, schedule.triggerAtMillis),
            )
        }
    }

    private fun immutableFlag(): Int =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_IMMUTABLE
        } else {
            0
        }

    companion object {
        private const val TAG = "ReminderScheduler"
    }
}
