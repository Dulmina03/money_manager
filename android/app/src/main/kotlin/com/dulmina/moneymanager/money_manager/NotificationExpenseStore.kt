package com.dulmina.moneymanager.money_manager

import android.content.ContentValues
import android.content.Context
import android.database.sqlite.SQLiteDatabase
import android.util.Log
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

data class PendingExpense(
    val idempotencyKey: String,
    val amountMinor: Long,
    val categoryId: Int,
    val title: String,
    val occurredAtMillis: Long,
    val source: String = "notification",
    val isSynced: Boolean = false,
) {
    fun toJson(): JSONObject =
        JSONObject()
            .put("idempotencyKey", idempotencyKey)
            .put("amountMinor", amountMinor)
            .put("categoryId", categoryId)
            .put("title", title)
            .put("occurredAtMillis", occurredAtMillis)
            .put("source", source)
            .put("isSynced", isSynced)

    fun toMap(): Map<String, Any?> =
        mapOf(
            "idempotencyKey" to idempotencyKey,
            "amountMinor" to amountMinor,
            "categoryId" to categoryId,
            "title" to title,
            "occurredAtMillis" to occurredAtMillis,
            "source" to source,
            "isSynced" to isSynced,
        )

    companion object {
        fun fromJson(obj: JSONObject): PendingExpense =
            PendingExpense(
                idempotencyKey = obj.getString("idempotencyKey"),
                amountMinor = obj.getLong("amountMinor"),
                categoryId = obj.getInt("categoryId"),
                title = obj.getString("title"),
                occurredAtMillis = obj.getLong("occurredAtMillis"),
                source = obj.optString("source", "notification"),
                isSynced = obj.optBoolean("isSynced", false),
            )
    }
}

/**
 * Manages durable persistence of expenses saved from notification RemoteInput replies.
 * Writes directly to the app's SQLite database when available and maintains an inbox journal
 * in SharedPreferences for seamless reconciliation into Drift when Flutter opens.
 */
class NotificationExpenseStore(private val context: Context) {
    private val prefs =
        context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    fun recordExpense(expense: PendingExpense): Boolean {
        if (isHandled(expense.idempotencyKey)) {
            Log.i(TAG, "Expense already handled for idempotencyKey=${expense.idempotencyKey}")
            return false
        }

        markHandled(expense.idempotencyKey)

        // Try direct SQLite write into Drift's money_manager.sqlite
        val directWritten = tryDirectSqliteInsert(expense)
        val recorded = expense.copy(isSynced = directWritten)

        // Persist in durable inbox journal so Flutter can reconcile if needed
        val current = readAll().toMutableList()
        current.add(recorded)
        saveAll(current)
        Log.i(TAG, "Recorded notification expense: ${expense.title} amountMinor=${expense.amountMinor} directWritten=$directWritten")
        return true
    }

    fun isHandled(idempotencyKey: String): Boolean {
        val set = prefs.getStringSet(KEY_HANDLED_KEYS, emptySet()) ?: emptySet()
        return set.contains(idempotencyKey)
    }

    private fun markHandled(idempotencyKey: String) {
        val set = (prefs.getStringSet(KEY_HANDLED_KEYS, emptySet()) ?: emptySet()).toMutableSet()
        set.add(idempotencyKey)
        val trimmed = if (set.size > 200) set.toList().takeLast(200).toSet() else set
        prefs.edit().putStringSet(KEY_HANDLED_KEYS, trimmed).apply()
    }

    fun readAll(): List<PendingExpense> {
        val raw = prefs.getString(KEY_PENDING_JSON, null) ?: return emptyList()
        return try {
            val array = JSONArray(raw)
            buildList {
                for (i in 0 until array.length()) {
                    add(PendingExpense.fromJson(array.getJSONObject(i)))
                }
            }
        } catch (_: Exception) {
            emptyList()
        }
    }

    fun getPendingForFlutter(): List<PendingExpense> = readAll()

    fun markSynced(idempotencyKey: String) {
        val current = readAll().filterNot { it.idempotencyKey == idempotencyKey }
        saveAll(current)
    }

    fun clearAll() {
        saveAll(emptyList())
    }

    private fun saveAll(list: List<PendingExpense>) {
        val array = JSONArray()
        for (item in list) {
            array.put(item.toJson())
        }
        prefs.edit().putString(KEY_PENDING_JSON, array.toString()).apply()
    }

    /**
     * Attempts direct background insert into Drift's SQLite database file without Flutter.
     *
     * Drift stores `DateTimeColumn` values as **Unix seconds** (integer) by default
     * (`storeDateTimeAsText = false`). We must write the same format so Drift can
     * read the row back without a FormatException.
     */
    private fun tryDirectSqliteInsert(expense: PendingExpense): Boolean {
        val dbFile = findDatabaseFile() ?: return false
        return try {
            SQLiteDatabase.openDatabase(dbFile.path, null, SQLiteDatabase.OPEN_READWRITE).use { db ->
                // Drift default: DateTime stored as Unix seconds (not millis, not ISO text)
                val nowUnixSeconds = System.currentTimeMillis() / 1000
                val occurredUnixSeconds = expense.occurredAtMillis / 1000

                val values = ContentValues().apply {
                    put("amount_minor", expense.amountMinor)
                    put("type", "expense")
                    put("category_id", expense.categoryId)
                    put("title", expense.title)
                    putNull("note")
                    put("occurred_at", occurredUnixSeconds)
                    put("created_at", nowUnixSeconds)
                    put("updated_at", nowUnixSeconds)
                    put("source", expense.source)
                    put("idempotency_key", expense.idempotencyKey)
                }
                val rowId = db.insertWithOnConflict("transactions", null, values, SQLiteDatabase.CONFLICT_IGNORE)
                rowId != -1L
            }
        } catch (e: Exception) {
            Log.w(TAG, "Direct SQLite insert skipped or failed (will reconcile in Flutter): ${e.message}")
            false
        }
    }

    private fun findDatabaseFile(): File? {
        val appDataDir = context.applicationInfo.dataDir
        val candidates = listOf(
            File(context.filesDir.parentFile, "app_flutter/money_manager.sqlite"),
            File(appDataDir, "app_flutter/money_manager.sqlite"),
            context.getDatabasePath("money_manager.sqlite"),
            File(context.filesDir, "money_manager.sqlite"),
        )
        return candidates.firstOrNull { it.exists() }
    }

    companion object {
        private const val TAG = "NotificationExpenseStore"
        private const val PREFS_NAME = "notification_expense_store"
        private const val KEY_PENDING_JSON = "pending_expenses_json"
        private const val KEY_HANDLED_KEYS = "handled_idempotency_keys"
    }
}

