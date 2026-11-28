package com.dulmina.moneymanager.money_manager

import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar

/**
 * Minimal native recurrence advance so alarms can re-arm after firing
 * without requiring the Flutter engine (important after reboot / Doze).
 *
 * Mirrors the Dart engine rules for daily / weekly / monthly / custom intervals.
 * Monthly missing dates are skipped (never clamped / overflowed).
 */
object NativeRecurrence {
    fun nextTriggerMillis(
        afterMillis: Long,
        hour: Int,
        minute: Int,
        recurrenceType: String,
        recurrenceJson: String,
        oneTimeAtMillis: Long?,
    ): Long? {
        val after = Calendar.getInstance().apply { timeInMillis = afterMillis }
        return when (recurrenceType) {
            "oneTime" -> {
                if (oneTimeAtMillis == null) null
                else if (oneTimeAtMillis > afterMillis) oneTimeAtMillis else null
            }
            "daily" -> nextDaily(after, hour, minute)
            "weekly" -> {
                val weekdays = parseWeekdays(recurrenceJson)
                nextWeekly(after, hour, minute, weekdays)
            }
            "monthly" -> {
                val day = parseDayOfMonth(recurrenceJson) ?: 1
                nextMonthly(after, hour, minute, day)
            }
            "custom" -> {
                val weekdays = parseWeekdays(recurrenceJson)
                if (weekdays.isNotEmpty()) {
                    nextWeekly(after, hour, minute, weekdays)
                } else {
                    nextCustomInterval(after, hour, minute, recurrenceJson)
                }
            }
            else -> nextDaily(after, hour, minute)
        }
    }

    private fun nextDaily(after: Calendar, hour: Int, minute: Int): Long {
        val candidate = atTime(after, hour, minute)
        if (candidate.timeInMillis > after.timeInMillis) return candidate.timeInMillis
        candidate.add(Calendar.DAY_OF_MONTH, 1)
        return candidate.timeInMillis
    }

    private fun nextWeekly(
        after: Calendar,
        hour: Int,
        minute: Int,
        weekdays: Set<Int>,
    ): Long? {
        if (weekdays.isEmpty()) return nextDaily(after, hour, minute)
        // Dart DateTime.weekday: Mon=1…Sun=7. Calendar: Sun=1…Sat=7.
        for (offset in 0 until 14) {
            val day = (after.clone() as Calendar).apply {
                add(Calendar.DAY_OF_MONTH, offset)
            }
            val dartWeekday = toDartWeekday(day.get(Calendar.DAY_OF_WEEK))
            if (!weekdays.contains(dartWeekday)) continue
            val candidate = atTime(day, hour, minute)
            if (candidate.timeInMillis > after.timeInMillis) {
                return candidate.timeInMillis
            }
        }
        return null
    }

    private fun nextMonthly(
        after: Calendar,
        hour: Int,
        minute: Int,
        dayOfMonth: Int,
    ): Long? {
        var year = after.get(Calendar.YEAR)
        var month = after.get(Calendar.MONTH) // 0-based
        for (i in 0 until 48) {
            val daysInMonth = daysInMonth(year, month)
            if (dayOfMonth in 1..daysInMonth) {
                val candidate = Calendar.getInstance().apply {
                    clear()
                    set(year, month, dayOfMonth, hour, minute, 0)
                    set(Calendar.MILLISECOND, 0)
                }
                if (candidate.timeInMillis > after.timeInMillis) {
                    return candidate.timeInMillis
                }
            }
            month += 1
            if (month > Calendar.DECEMBER) {
                month = Calendar.JANUARY
                year += 1
            }
        }
        return null
    }

    private fun nextCustomInterval(
        after: Calendar,
        hour: Int,
        minute: Int,
        recurrenceJson: String,
    ): Long? {
        val obj = runCatching { JSONObject(recurrenceJson) }.getOrNull() ?: return null
        val interval = obj.optInt("interval", 1).coerceAtLeast(1)
        val unit = obj.optString("intervalUnit", "days")
        val anchorIso =
            if (obj.has("anchorAt") && !obj.isNull("anchorAt")) {
                obj.optString("anchorAt")
            } else {
                null
            }
        val anchorMillis = anchorIso?.takeIf { it.isNotBlank() }?.let {
            runCatching { java.time.Instant.parse(it).toEpochMilli() }.getOrNull()
                ?: runCatching {
                    // Dart DateTime.toIso8601String may lack Z; try local parse.
                    java.time.LocalDateTime.parse(it.take(19))
                        .atZone(java.time.ZoneId.systemDefault())
                        .toInstant()
                        .toEpochMilli()
                }.getOrNull()
        } ?: atTime(after, hour, minute).timeInMillis

        val anchor = Calendar.getInstance().apply { timeInMillis = anchorMillis }

        return when (unit) {
            "weeks" -> nextAnchoredDays(after, hour, minute, interval * 7, anchor)
            "months" -> nextAnchoredMonths(after, hour, minute, interval, anchor)
            else -> nextAnchoredDays(after, hour, minute, interval, anchor)
        }
    }

    private fun nextAnchoredDays(
        after: Calendar,
        hour: Int,
        minute: Int,
        stepDays: Int,
        anchor: Calendar,
    ): Long {
        val day = (anchor.clone() as Calendar).apply {
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        while (true) {
            val candidate = atTime(day, hour, minute)
            if (candidate.timeInMillis > after.timeInMillis) {
                return candidate.timeInMillis
            }
            day.add(Calendar.DAY_OF_MONTH, stepDays)
        }
    }

    private fun nextAnchoredMonths(
        after: Calendar,
        hour: Int,
        minute: Int,
        stepMonths: Int,
        anchor: Calendar,
    ): Long? {
        val dayOfMonth = anchor.get(Calendar.DAY_OF_MONTH)
        var year = anchor.get(Calendar.YEAR)
        var month = anchor.get(Calendar.MONTH)
        for (i in 0 until 240) {
            val dim = daysInMonth(year, month)
            if (dayOfMonth <= dim) {
                val candidate = Calendar.getInstance().apply {
                    clear()
                    set(year, month, dayOfMonth, hour, minute, 0)
                    set(Calendar.MILLISECOND, 0)
                }
                if (candidate.timeInMillis > after.timeInMillis) {
                    return candidate.timeInMillis
                }
            }
            month += stepMonths
            while (month > Calendar.DECEMBER) {
                month -= 12
                year += 1
            }
        }
        return null
    }

    private fun atTime(day: Calendar, hour: Int, minute: Int): Calendar {
        return (day.clone() as Calendar).apply {
            set(Calendar.HOUR_OF_DAY, hour)
            set(Calendar.MINUTE, minute)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
    }

    private fun daysInMonth(year: Int, monthZeroBased: Int): Int {
        val cal = Calendar.getInstance().apply {
            set(Calendar.YEAR, year)
            set(Calendar.MONTH, monthZeroBased)
            set(Calendar.DAY_OF_MONTH, 1)
        }
        return cal.getActualMaximum(Calendar.DAY_OF_MONTH)
    }

    private fun toDartWeekday(calendarDayOfWeek: Int): Int {
        // Calendar: Sun=1 … Sat=7 → Dart: Mon=1 … Sun=7
        return if (calendarDayOfWeek == Calendar.SUNDAY) 7 else calendarDayOfWeek - 1
    }

    private fun parseWeekdays(json: String): Set<Int> {
        return try {
            val arr = JSONObject(json).optJSONArray("weekdays") ?: JSONArray()
            buildSet {
                for (i in 0 until arr.length()) {
                    val v = arr.optInt(i, -1)
                    if (v in 1..7) add(v)
                }
            }
        } catch (_: Exception) {
            emptySet()
        }
    }

    private fun parseDayOfMonth(json: String): Int? {
        return try {
            val value = JSONObject(json).optInt("dayOfMonth", -1)
            if (value in 1..31) value else null
        } catch (_: Exception) {
            null
        }
    }
}
