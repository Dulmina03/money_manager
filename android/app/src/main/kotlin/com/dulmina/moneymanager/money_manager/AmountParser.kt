package com.dulmina.moneymanager.money_manager

import java.util.Locale

object AmountParser {
    /**
     * Parses a user-entered amount string into integer minor units (scale 100, e.g. cents/paisa).
     *
     * Valid inputs:
     * - "250" -> 25000L
     * - "250.5" -> 25050L
     * - "250.75" -> 25075L
     * - "LKR 250" -> 25000L
     * - "Rs. 250.00" -> 25000L
     * - "  250  " -> 25000L
     *
     * Invalid inputs return null:
     * - null or blank
     * - negative numbers ("-250")
     * - zero ("0", "0.00")
     * - non-numeric ("abc", "twenty")
     * - more than 2 decimal places ("250.123")
     * - unreasonably large (> 1,000,000,000)
     */
    fun parseToMinorUnits(raw: String?): Long? {
        if (raw == null) return null
        var cleaned = raw.trim()
        if (cleaned.isEmpty()) return null

        // Strip common currency prefixes: LKR, RS, RS., USD, EUR, $, etc.
        val prefixes = listOf("LKR", "RS.", "RS", "USD", "EUR", "GBP", "$")
        for (prefix in prefixes) {
            if (cleaned.uppercase(Locale.US).startsWith(prefix)) {
                cleaned = cleaned.substring(prefix.length).trim()
                break
            }
        }

        if (cleaned.isEmpty()) return null
        if (cleaned.startsWith("-")) return null

        val parts = cleaned.split('.')
        if (parts.size > 2) return null

        val wholePartStr = parts[0]
        if (wholePartStr.isEmpty() && parts.size == 1) return null

        val wholePart = if (wholePartStr.isEmpty()) 0L else wholePartStr.toLongOrNull() ?: return null
        if (wholePart < 0) return null

        val fractionPart: Long
        if (parts.size == 2) {
            val fracStr = parts[1]
            if (fracStr.length > 2) return null
            if (fracStr.any { !it.isDigit() }) return null
            fractionPart = when (fracStr.length) {
                1 -> fracStr.toLong() * 10
                2 -> fracStr.toLong()
                else -> 0L
            }
        } else {
            fractionPart = 0L
        }

        val totalMinor = wholePart * 100 + fractionPart

        if (totalMinor <= 0L) return null
        if (totalMinor > 100_000_000_000L) return null

        return totalMinor
    }

    fun formatMinorUnits(minorUnits: Long): String {
        val whole = minorUnits / 100
        val frac = minorUnits % 100
        return String.format(Locale.US, "%d.%02d", whole, frac)
    }
}

