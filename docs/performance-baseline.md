# Performance Baseline & Bottleneck Investigation

## 1. Overview
Investigation into application startup, database access patterns, widget rebuilding, and background execution efficiency.

## 2. Baseline Measurements & Architecture Profiling

### A. App Startup & Bootstrap
- **Flow**: `main()` -> `bootstrap()` -> Drift database connection -> `syncPendingNotificationExpenses()` -> `resyncAll()` -> `runApp()`.
- **Finding**: Startup runs sequential asynchronous reconciliation before the first frame is painted (`await syncPendingNotificationExpenses()`, `await resyncAll()`).
- **Impact**: On cold start with multiple reminders or pending items, app splash duration increases.
- **Optimization Strategy**: While `ensureInitialized()` is necessary, the background reconciliation calls can run concurrently (`Future.wait`) or complete asynchronously after `runApp()` triggers the initial splash render, keeping the UI thread unblocked.

### B. Database Query Efficiency
- **Transactions & Summaries**: `TransactionRepository.sumForMonth` executes two separate full scans (`select()..where(...)`) for income and expense sums.
- **Impact**: As transaction history grows past 5,000+ records, calculating monthly sums in Dart code (`rows.fold(...)`) will cause memory spikes and UI stutter.
- **Optimization Strategy**: Use SQLite aggregation queries (`selectOnly()..addColumns([amountMinor.sum()])..where(...)`) directly in SQLite engine rather than loading all row objects into Dart memory.

### C. List & Widget Rebuilds
- **Transaction History**: `TransactionsScreen` groups and sorts the full list on every stream emission in Dart memory (`groupByDay(list)`).
- **Optimization Strategy**: Implement pagination / windowing (e.g. limit queries by selected month or lazy chunking) to prevent rebuilding large item lists simultaneously.

### D. Asset & Memory Management
- **Icons & Graphics**: Vector icons from `Icons.*` are bundled and fast; no heavy uncompressed bitmaps detected.
- **Memory**: Drift connection closes cleanly; SharedPreferences caches are lightweight JSON journals with size capping (200 keys max for deduplication).

## 3. Dedicated Optimization Milestone
These findings form the baseline for the future dedicated Performance Optimization milestone.
