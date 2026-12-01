package com.dulmina.moneymanager.money_manager

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

data class ScheduledReminder(
    val reminderId: Int,
    val categoryId: Int,
    val title: String,
    val message: String,
    val triggerAtMillis: Long,
    val enabled: Boolean,
    val hour: Int = 9,
    val minute: Int = 0,
    val recurrenceType: String = "daily",
    val recurrenceJson: String = "{}",
    val oneTimeAtMillis: Long? = null,
) {
    fun toJson(): JSONObject =
        JSONObject()
            .put("reminderId", reminderId)
            .put("categoryId", categoryId)
            .put("title", title)
            .put("message", message)
            .put("triggerAtMillis", triggerAtMillis)
            .put("enabled", enabled)
            .put("hour", hour)
            .put("minute", minute)
            .put("recurrenceType", recurrenceType)
            .put("recurrenceJson", recurrenceJson)
            .put("oneTimeAtMillis", oneTimeAtMillis)

    companion object {
        fun fromJson(obj: JSONObject): ScheduledReminder =
            ScheduledReminder(
                reminderId = obj.getInt("reminderId"),
                categoryId = obj.optInt("categoryId", 0),
                title = obj.optString("title", "Reminder"),
                message = obj.optString("message", ""),
                triggerAtMillis = obj.getLong("triggerAtMillis"),
                enabled = obj.optBoolean("enabled", true),
                hour = obj.optInt("hour", 9),
                minute = obj.optInt("minute", 0),
                recurrenceType = obj.optString("recurrenceType", "daily"),
                recurrenceJson = obj.optString("recurrenceJson", "{}"),
                oneTimeAtMillis =
                    if (obj.has("oneTimeAtMillis") && !obj.isNull("oneTimeAtMillis")) {
                        obj.getLong("oneTimeAtMillis")
                    } else {
                        null
                    },
            )
    }
}

/**
 * Durable snapshot of next alarm times so [BootCompletedReceiver] can re-arm
 * AlarmManager without requiring the Flutter engine to be running.
 */
class ReminderScheduleStore(context: Context) {
    private val prefs =
        context.applicationContext.getSharedPreferences(ReminderIds.PREFS_NAME, Context.MODE_PRIVATE)

    fun replaceAll(schedules: List<ScheduledReminder>, commit: Boolean = false) {
        val array = JSONArray()
        for (item in schedules) {
            array.put(item.toJson())
        }
        val editor = prefs.edit().putString(ReminderIds.PREFS_SCHEDULE_JSON, array.toString())
        if (commit) {
            editor.commit()
        } else {
            editor.apply()
        }
    }

    fun readAll(): List<ScheduledReminder> {
        val raw = prefs.getString(ReminderIds.PREFS_SCHEDULE_JSON, null) ?: return emptyList()
        return try {
            val array = JSONArray(raw)
            buildList {
                for (i in 0 until array.length()) {
                    runCatching {
                        val obj = array.getJSONObject(i)
                        val item = ScheduledReminder.fromJson(obj)
                        if (item.reminderId > 0 && item.triggerAtMillis > 0L) {
                            add(item)
                        }
                    }
                }
            }
        } catch (_: Exception) {
            emptyList()
        }
    }

    fun upsert(schedule: ScheduledReminder, commit: Boolean = false) {
        val current = readAll().filterNot { it.reminderId == schedule.reminderId }.toMutableList()
        if (schedule.enabled && schedule.triggerAtMillis > 0L) {
            current.add(schedule)
        }
        replaceAll(current, commit = commit)
    }

    fun remove(reminderId: Int, commit: Boolean = false) {
        replaceAll(readAll().filterNot { it.reminderId == reminderId }, commit = commit)
    }

    fun markEventHandled(eventId: String): Boolean {
        val existing = prefs.getStringSet(ReminderIds.PREFS_HANDLED_EVENTS, emptySet())?.toMutableSet()
            ?: mutableSetOf()
        if (existing.contains(eventId)) return false
        existing.add(eventId)
        val trimmed = if (existing.size > 200) existing.toList().takeLast(200).toSet() else existing
        prefs.edit().putStringSet(ReminderIds.PREFS_HANDLED_EVENTS, trimmed).apply()
        return true
    }
}
