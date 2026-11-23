package com.dulmina.moneymanager.money_manager

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.SystemClock
import android.provider.Settings
import android.util.Log
import androidx.core.app.NotificationManagerCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "com.dulmina.moneymanager/reminders"
    private var pendingNotificationPermissionResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        Log.i("PERF_TIMING", "[ACTIVITY_ON_CREATE] +0ms (clock: ${SystemClock.elapsedRealtime()})")
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                val scheduler = ReminderScheduler(this)
                when (call.method) {
                    "recordTiming" -> {
                        val event = call.argument<String>("event") ?: "unknown"
                        val elapsed = call.argument<Number>("elapsed")?.toLong() ?: 0L
                        Log.i("PERF_TIMING", "[$event] +${elapsed}ms (clock: ${SystemClock.elapsedRealtime()})")
                        result.success(true)
                    }
                    "schedule" -> {
                        val reminderId = call.argument<Int>("reminderId")
                        val categoryId = call.argument<Int>("categoryId") ?: 0
                        val title = call.argument<String>("title") ?: "Reminder"
                        val message = call.argument<String>("message") ?: ""
                        val triggerAt = call.argument<Number>("triggerAtMillis")?.toLong()
                        val hour = call.argument<Int>("hour") ?: 9
                        val minute = call.argument<Int>("minute") ?: 0
                        val recurrenceType = call.argument<String>("recurrenceType") ?: "daily"
                        val recurrenceJson = call.argument<String>("recurrenceJson") ?: "{}"
                        val oneTimeAt = call.argument<Number>("oneTimeAtMillis")?.toLong()
                        if (reminderId == null || triggerAt == null) {
                            result.error("bad_args", "reminderId and triggerAtMillis required", null)
                            return@setMethodCallHandler
                        }
                        result.success(
                            scheduler.schedule(
                                reminderId = reminderId,
                                categoryId = categoryId,
                                title = title,
                                message = message,
                                triggerAtMillis = triggerAt,
                                hour = hour,
                                minute = minute,
                                recurrenceType = recurrenceType,
                                recurrenceJson = recurrenceJson,
                                oneTimeAtMillis = oneTimeAt,
                            ),
                        )
                    }

                    "cancel" -> {
                        val reminderId = call.argument<Int>("reminderId")
                        if (reminderId == null) {
                            result.error("bad_args", "reminderId required", null)
                            return@setMethodCallHandler
                        }
                        scheduler.cancel(reminderId)
                        result.success(true)
                    }

                    "cancelAll" -> {
                        scheduler.cancelAll()
                        result.success(true)
                    }

                    "rescheduleAll" -> {
                        @Suppress("UNCHECKED_CAST")
                        val raw = call.argument<List<Map<String, Any?>>>("schedules")
                        if (raw != null) {
                            val store = ReminderScheduleStore(this)
                            val parsed = raw.mapNotNull { map ->
                                val id = (map["reminderId"] as? Number)?.toInt() ?: return@mapNotNull null
                                val trigger = (map["triggerAtMillis"] as? Number)?.toLong()
                                    ?: return@mapNotNull null
                                ScheduledReminder(
                                    reminderId = id,
                                    categoryId = (map["categoryId"] as? Number)?.toInt() ?: 0,
                                    title = map["title"] as? String ?: "Reminder",
                                    message = map["message"] as? String ?: "",
                                    triggerAtMillis = trigger,
                                    enabled = map["enabled"] as? Boolean ?: true,
                                    hour = (map["hour"] as? Number)?.toInt() ?: 9,
                                    minute = (map["minute"] as? Number)?.toInt() ?: 0,
                                    recurrenceType = map["recurrenceType"] as? String ?: "daily",
                                    recurrenceJson = map["recurrenceJson"] as? String ?: "{}",
                                    oneTimeAtMillis = (map["oneTimeAtMillis"] as? Number)?.toLong(),
                                )
                            }
                            store.replaceAll(parsed)
                        }
                        val count = scheduler.rescheduleAllFromStore()
                        result.success(count)
                    }

                    "canScheduleExactAlarms" -> {
                        result.success(scheduler.canScheduleExactAlarms())
                    }

                    "areNotificationsEnabled" -> {
                        result.success(NotificationManagerCompat.from(this).areNotificationsEnabled())
                    }

                    "requestNotificationPermission" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            if (checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) ==
                                android.content.pm.PackageManager.PERMISSION_GRANTED
                            ) {
                                result.success(true)
                            } else {
                                pendingNotificationPermissionResult = result
                                requestPermissions(
                                    arrayOf(android.Manifest.permission.POST_NOTIFICATIONS),
                                    NOTIFICATION_PERMISSION_REQUEST_CODE,
                                )
                            }
                        } else {
                            result.success(NotificationManagerCompat.from(this).areNotificationsEnabled())
                        }
                    }

                    "openExactAlarmSettings" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            val intent = Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM).apply {
                                data = Uri.parse("package:$packageName")
                            }
                            startActivity(intent)
                            result.success(true)
                        } else {
                            result.success(false)
                        }
                    }

                    "openNotificationSettings" -> {
                        val intent = Intent().apply {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                action = Settings.ACTION_APP_NOTIFICATION_SETTINGS
                                putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                            } else {
                                action = Settings.ACTION_APPLICATION_DETAILS_SETTINGS
                                data = Uri.parse("package:$packageName")
                            }
                        }
                        startActivity(intent)
                        result.success(true)
                    }

                    "getPendingNotificationExpenses" -> {
                        val store = NotificationExpenseStore(this)
                        val items = store.getPendingForFlutter().map { it.toMap() }
                        result.success(items)
                    }

                    "markNotificationExpenseSynced" -> {
                        val key = call.argument<String>("idempotencyKey")
                        if (key != null) {
                            NotificationExpenseStore(this).markSynced(key)
                            result.success(true)
                        } else {
                            result.error("bad_args", "idempotencyKey required", null)
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == NOTIFICATION_PERMISSION_REQUEST_CODE) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == android.content.pm.PackageManager.PERMISSION_GRANTED
            pendingNotificationPermissionResult?.success(granted)
            pendingNotificationPermissionResult = null
        }
    }

    companion object {
        private const val NOTIFICATION_PERMISSION_REQUEST_CODE = 1101
    }
}
