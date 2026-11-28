package com.dulmina.moneymanager.money_manager

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.app.RemoteInput

/**
 * Handles direct RemoteInput expense replies from reminder notifications.
 *
 * Validates the amount, enforces idempotency, persists durably (without requiring
 * Flutter to launch), and updates the notification with confirmation or error feedback.
 */
class NotificationReplyReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        if (intent == null || intent.action != ReminderIds.ACTION_REPLY) return

        val reminderId = intent.getIntExtra(ReminderIds.EXTRA_REMINDER_ID, -1)
        if (reminderId < 0) return

        val categoryId = intent.getIntExtra(ReminderIds.EXTRA_CATEGORY_ID, 0)
        val title = intent.getStringExtra(ReminderIds.EXTRA_TITLE) ?: "Reminder"
        val triggerAt = intent.getLongExtra(ReminderIds.EXTRA_TRIGGER_AT, System.currentTimeMillis())
        val eventId = intent.getStringExtra(ReminderIds.EXTRA_EVENT_ID)
            ?: ReminderIds.eventId(reminderId, triggerAt)

        val bundle = RemoteInput.getResultsFromIntent(intent)
        val rawInput = bundle?.getCharSequence(ReminderIds.EXTRA_REPLY_AMOUNT)?.toString()

        val notificationId = ReminderIds.notificationIdFor(reminderId)

        val amountMinor = AmountParser.parseToMinorUnits(rawInput)
        if (amountMinor == null) {
            Log.w(TAG, "Invalid amount entered: '$rawInput'")
            showErrorNotification(
                context = context,
                notificationId = notificationId,
                reminderId = reminderId,
                categoryId = categoryId,
                title = title,
                triggerAt = triggerAt,
                eventId = eventId,
                errorMessage = "Invalid amount '$rawInput'. Enter a positive number (e.g. 250).",
            )
            return
        }

        val idempotencyKey = "notification-$eventId"
        val store = NotificationExpenseStore(context)

        val expense = PendingExpense(
            idempotencyKey = idempotencyKey,
            amountMinor = amountMinor,
            categoryId = categoryId,
            title = title,
            occurredAtMillis = triggerAt,
            source = "notification",
        )

        val saved = store.recordExpense(expense)
        val formatted = AmountParser.formatMinorUnits(amountMinor)

        showSuccessNotification(
            context = context,
            notificationId = notificationId,
            title = title,
            formattedAmount = formatted,
            isDuplicate = !saved,
        )
    }

    private fun showSuccessNotification(
        context: Context,
        notificationId: Int,
        title: String,
        formattedAmount: String,
        isDuplicate: Boolean,
    ) {
        val message = if (isDuplicate) {
            "Expense already recorded: LKR $formattedAmount for $title"
        } else {
            "Saved expense: LKR $formattedAmount for $title"
        }

        val notification = NotificationCompat.Builder(context, ReminderIds.CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("Expense Recorded")
            .setContentText(message)
            .setStyle(NotificationCompat.BigTextStyle().bigText(message))
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setAutoCancel(true)
            .setTimeoutAfter(8000)
            .build()

        try {
            NotificationManagerCompat.from(context).notify(notificationId, notification)
        } catch (_: SecurityException) {
        }
    }

    private fun showErrorNotification(
        context: Context,
        notificationId: Int,
        reminderId: Int,
        categoryId: Int,
        title: String,
        triggerAt: Long,
        eventId: String,
        errorMessage: String,
    ) {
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

        val flag = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }

        val replyPendingIntent = PendingIntent.getBroadcast(
            context,
            reminderId,
            replyIntent,
            flag,
        )

        val replyAction = NotificationCompat.Action.Builder(
            R.mipmap.ic_launcher,
            "Try again",
            replyPendingIntent,
        )
            .addRemoteInput(remoteInput)
            .setAllowGeneratedReplies(false)
            .build()

        val notification = NotificationCompat.Builder(context, ReminderIds.CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(errorMessage)
            .setStyle(NotificationCompat.BigTextStyle().bigText(errorMessage))
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .addAction(replyAction)
            .setAutoCancel(true)
            .build()

        try {
            NotificationManagerCompat.from(context).notify(notificationId, notification)
        } catch (_: SecurityException) {
        }
    }

    companion object {
        private const val TAG = "NotificationReply"
    }
}

