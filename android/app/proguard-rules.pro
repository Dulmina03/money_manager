# Flutter & Native Keep Rules

# Keep Native BroadcastReceivers and Alarm scheduling entry points
-keep class com.dulmina.moneymanager.money_manager.ReminderAlarmReceiver { *; }
-keep class com.dulmina.moneymanager.money_manager.NotificationReplyReceiver { *; }
-keep class com.dulmina.moneymanager.money_manager.BootCompletedReceiver { *; }
-keep class com.dulmina.moneymanager.money_manager.MainActivity { *; }

# Keep data structures exchanged via MethodChannel
-keep class com.dulmina.moneymanager.money_manager.PendingExpense { *; }
-keep class com.dulmina.moneymanager.money_manager.ReminderItem { *; }

# Drift / SQLite native reflection
-keep class * extends com.example.drift.** { *; }

