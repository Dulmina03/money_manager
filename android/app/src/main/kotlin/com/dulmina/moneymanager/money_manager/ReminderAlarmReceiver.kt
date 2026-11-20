package com.dulmina.moneymanager.money_manager

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.app.RemoteInput

/**
 * Fires when AlarmManager delivers a reminder.
 *
 * Shows a local notification and re-arms the next occurrence natively when
 * possible. Milestone 12 will extend this with RemoteInput reply actions using
 * [ReminderIds.EXTRA_EVENT_ID] for idempotent expense saves.
 */
class ReminderAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        if (intent?.action != ReminderIds.ACTION_FIRE) return

        val reminderId = intent.getIntExtra(ReminderIds.EXTRA_REMINDER_ID, -1)
        if (reminderId < 0) return

        val categoryId = intent.getIntExtra(ReminderIds.EXTRA_CATEGORY_ID, 0)
        val title = intent.getStringExtra(ReminderIds.EXTRA_TITLE) ?: "Money Manager"
        val message = intent.getStringExtra(ReminderIds.EXTRA_MESSAGE)
            ?: "How much did you spend?"
        val triggerAt = intent.getLongExtra(ReminderIds.EXTRA_TRIGGER_AT, 0L)
        val eventId = intent.getStringExtra(ReminderIds.EXTRA_EVENT_ID)
            ?: ReminderIds.eventId(reminderId, triggerAt)

        val store = ReminderScheduleStore(context)
        if (!store.markEventHandled(eventId)) {
            return
        }

        ensureChannel(context)

        val openApp = PendingIntent.getActivity(
            context,
            reminderId,
            Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra(ReminderIds.EXTRA_REMINDER_ID, reminderId)
                putExtra(ReminderIds.EXTRA_EVENT_ID, eventId)
                putExtra(ReminderIds.EXTRA_CATEGORY_ID, categoryId)
            },
            PendingIntent.FLAG_UPDATE_CURRENT or immutableFlag(),
        )

        val remoteInput = RemoteInput.Builder(ReminderIds.EXTRA_REPLY_AMOUNT)
            .setLabel("Enter amount (e.g. 250)")
            .build()

        val replyIntent = Intent(context, NotificationReplyReceiver::class.java).apply {
            action = ReminderIds.ACTION_REPLY
            putExtra(ReminderIds.EXTRA_REMINDER_ID, reminderId)
            putExtra(ReminderIds.EXTRA_CATEGORY_ID, categoryId)
            putExtra(ReminderIds.EXTRA_TITLE, title)
            putExtra(ReminderIds.EXTRA_TRIGGER_AT, triggerAt)
            putExtra(ReminderIds.EXTRA_EVENT_ID, eventId)
        }

        val replyFlag = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }

        val replyPendingIntent = PendingIntent.getBroadcast(
            context,
            reminderId,
            replyIntent,
            replyFlag,
        )

        val replyAction = NotificationCompat.Action.Builder(
            R.mipmap.ic_launcher,
            "Enter expense",
            replyPendingIntent,
        )
            .addRemoteInput(remoteInput)
            .setAllowGeneratedReplies(false)
            .build()

        val notification = NotificationCompat.Builder(context, ReminderIds.CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(message)
            .setStyle(NotificationCompat.BigTextStyle().bigText(message))
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(NotificationCompat.CATEGORY_REMINDER)
            .setAutoCancel(true)
            .setContentIntent(openApp)
            .addAction(replyAction)
            .setOnlyAlertOnce(true)
            .addExtras(
                android.os.Bundle().apply {
                    putInt(ReminderIds.EXTRA_REMINDER_ID, reminderId)
                    putInt(ReminderIds.EXTRA_CATEGORY_ID, categoryId)
                    putString(ReminderIds.EXTRA_EVENT_ID, eventId)
                    putLong(ReminderIds.EXTRA_TRIGGER_AT, triggerAt)
                },
            )
            .build()

        try {
            NotificationManagerCompat.from(context)
                .notify(ReminderIds.notificationIdFor(reminderId), notification)
        } catch (_: SecurityException) {
            // Permission denied — in-app manual entry remains available.
        }

        val previous = store.readAll().firstOrNull { it.reminderId == reminderId }
        store.remove(reminderId)

        if (previous != null && previous.recurrenceType != "oneTime") {
            val next = NativeRecurrence.nextTriggerMillis(
                afterMillis = maxOf(System.currentTimeMillis(), triggerAt),
                hour = previous.hour,
                minute = previous.minute,
                recurrenceType = previous.recurrenceType,
                recurrenceJson = previous.recurrenceJson,
                oneTimeAtMillis = previous.oneTimeAtMillis,
            )
            if (next != null) {
                ReminderScheduler(context).schedule(
                    reminderId = previous.reminderId,
                    categoryId = previous.categoryId,
                    title = previous.title,
                    message = previous.message,
                    triggerAtMillis = next,
                    hour = previous.hour,
                    minute = previous.minute,
                    recurrenceType = previous.recurrenceType,
                    recurrenceJson = previous.recurrenceJson,
                    oneTimeAtMillis = previous.oneTimeAtMillis,
                )
            }
        }
    }

    private fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = context.getSystemService(NotificationManager::class.java) ?: return
        val channel = NotificationChannel(
            ReminderIds.CHANNEL_ID,
            ReminderIds.CHANNEL_NAME,
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = "Spending reminders from Money Manager"
        }
        manager.createNotificationChannel(channel)
    }

    private fun immutableFlag(): Int =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
}
