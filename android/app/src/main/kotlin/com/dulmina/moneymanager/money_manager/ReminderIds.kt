package com.dulmina.moneymanager.money_manager

object ReminderIds {
    const val CHANNEL_ID = "money_manager_reminders"
    const val CHANNEL_NAME = "Spending reminders"

    const val ACTION_FIRE = "com.dulmina.moneymanager.action.REMINDER_FIRE"
    const val ACTION_BOOT = "com.dulmina.moneymanager.action.RESCHEDULE_AFTER_BOOT"
    const val ACTION_REPLY = "com.dulmina.moneymanager.action.NOTIFICATION_REPLY"

    const val EXTRA_REMINDER_ID = "reminder_id"
    const val EXTRA_CATEGORY_ID = "category_id"
    const val EXTRA_TITLE = "title"
    const val EXTRA_MESSAGE = "message"
    const val EXTRA_TRIGGER_AT = "trigger_at"
    const val EXTRA_REPLY_AMOUNT = "extra_reply_amount"
    /** Unique per scheduled firing — used for duplicate / idempotency guards (M12). */
    const val EXTRA_EVENT_ID = "event_id"

    const val PREFS_NAME = "reminder_schedule_store"
    const val PREFS_SCHEDULE_JSON = "schedules_json"
    const val PREFS_HANDLED_EVENTS = "handled_event_ids"

    fun requestCodeFor(reminderId: Int): Int = reminderId
    fun notificationIdFor(reminderId: Int): Int = 10_000 + reminderId

    fun eventId(reminderId: Int, triggerAtMillis: Long): String =
        "$reminderId-$triggerAtMillis"
}
