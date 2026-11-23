# AGENT PROGRESS — Money Manager

Last updated: 2026-11-20

## Current milestone

**Milestone 16 — Transaction UI Improvements & Data Import (COMPLETE — All Tests & Debug Build Verified)**
- **Transaction deletion**: Added delete button (trash icon) in AppBar when editing an existing transaction; confirmation dialog; invalidates month summary, recent, and all transaction providers after deletion.
- **Optional transaction title**: Removed mandatory title validation; empty title stored as empty string; selecting a category does NOT auto-populate the title; fallback display `—` in import when title is blank.
- **Fresh category selector**: `_pickCategory()` queries the database every time (no stale cached provider data); error dialog if DB fetch fails; supports both expense and income categories.
- **Form field order**: Amount → Category → Title → Note → Date & Time (as requested).
- **CSV, JSON & XLSX transaction import**: Full import feature accessible from Settings → Import Transactions.
  - XLSX: Supports Money Manager Excel exports (`01-01-2026_31-12-2026.xlsx`) with `Money Manager` sheet, duplicate `Account` column resolution, `LKR` and `Amount` column consistency validation, full date/time preservation, category emoji preservation, and file+row level idempotency.
  - CSV: RFC 4180 parser supporting quoted fields, multiline notes, escaped double quotes. Required columns: Date, Type, Amount. Optional: Time, Currency, Category, Title, Note.
  - JSON: Accepts bare transaction array or full app backup envelope (only `transactions` are imported).
  - LKR-only enforcement: rejects files with non-LKR currency column/field.
  - Interactive Preview: preview dialog with full counts, sums, and category breakdown before import.
  - Duplicate detection via deterministic idempotency keys; duplicates skipped, never overwritten.
  - Category matching by name (case-insensitive, partial); provisions categories with emojis automatically.
  - Atomic SQLite transaction: all rows inserted in a single DB transaction; failure rolls back everything.
  - Import summary screen: imported count, duplicates skipped, per-row errors.
  - Never modifies budgets, reminders, categories, settings, or existing transactions.
- **Restore Backup tile**: Wired the previously unused `_restoreJsonBackup` method to a new Settings tile.
- **GoRouter /import route**: Added `AppRoutes.import` constant and registered route in `app_router.dart`.
- **Documentation**: Import guide (`docs/import_guide.md`), sample CSV template, updated decisions.md and test-matrix.md.
- **Tests**: 19 new import tests (CSV parsing, quoted fields, multiline notes, type aliases, foreign currency rejection, LKR acceptance, empty file, missing columns, duplicates, unknown categories, JSON bare list, JSON backup envelope, malformed JSON, empty JSON, invalid dates, idempotency keys, budget preservation, reminder preservation, existing transaction preservation, unsupported file type). All 119 tests pass.

## Completed milestones

| Milestone | Status | Notes |
|---|---|---|
| 00 Environment & Orientation | DONE | Verified Ubuntu, Flutter, Android SDK, Git |
| 01 Project Initialization | DONE | Flutter app, Drift, Riverpod, go_router, initial baseline |
| 02 Design System | DONE | Purple & Mint theme, typography, tokens, shell |
| 03 SQLite/Drift Database | DONE | Schema v1, minor-units Money representation, migrations |
| 04 Custom Categories | DONE | Defaults, CRUD, icon/color, soft archive preserving history |
| 05 Transaction Entry | DONE | Income/expense entry, validation, minor units |
| 06 Transaction List | DONE | Search, filter, sorting, monthly totals |
| 07 Calendar View | DONE | Month nav, activity indicators, day detail, matching totals |
| 08 Financial Dashboard | DONE | Live totals, recent txns, budget & forecast previews |
| 09 Financial Reports | DONE | Category breakdown pie/donut charts, spending trends |
| 10 Budgets & Forecast | DONE | Monthly/category budgets, threshold alerts, month-end estimate |
| 11 Reminders | DONE | Recurrence engine, CRUD UI, Android AlarmManager, reboot receiver |
| 12 Notification Direct Entry | DONE | Kotlin RemoteInput, background persistence, idempotency, Flutter sync. Verified on Samsung Galaxy A04s (Android 14). |
| 13 Reliability | DONE | Timezone changes, system clock changes, overdue alarm advancement, multi-reminder concurrency, UI & performance audits. |
| Perf Performance Optimization | DONE | Asynchronous cold start microtask, native SQLite SUM queries. Merged to `dev`. |
| UI Colour Balance Refinement | DONE | Mint active switches & positive indicators, Lavender supporting surfaces, white cards, dual-event calendar dots. Merged to `dev`. |
| 14 Settings & Export | DONE | Permanent LKR currency, RFC 4180 CSV export, atomic JSON backup & restore (replace/merge), notification status help. Merged to `dev`. |
| 15 Android Release Preparation | DONE | Purple & Mint launcher icon, secure signing config, R8/ProGuard rules, release APK compiled. Merged to `dev`. |
| 16 Transaction Improvements & Data Import | DONE | Transaction delete, optional title, fresh category selector, form reorder, CSV/JSON import with LKR enforcement, duplicate detection, atomic insert, restore backup tile, GoRouter import route. Merged to `dev`. |
| 17 UI & Transaction Refinements | DONE | App launcher icon redesign, optional titles schema relax, category descriptions, settings cleanup. Merged to `dev`. |
| 18 Database & UI Performance Optimization | DONE | Drift schema v2 with indexes on occurredAt/type/categoryId, month-scoped query & provider, single-query grouped month summary, lazy ListView.builder. Merged to `dev`. |
| 19 Full UI Design Refinement | DONE | Applied balanced Light Purple & Mint palette with lavenderSurface/mintSurface/roseSurface tints, elevated dialogs, refined cards, chips, badges, and comparison headers across all major screens. Merged to `dev`. |
| 20 Cold Startup Profiling & Optimization | DONE | Diagnosed 10-13s debug delay (JIT VM service + Vulkan validation layer); guarded beforeOpen legacy check; early database/provider warm-up; stable placeholder cards. Release cold start: 700-800ms on Samsung Galaxy A04s (137 tests passing). |

## Performance & Reliability Tracking
- **Cold start profiling & optimization (Milestone 20)**: Measured across Debug, Profile, and Release builds on physical Samsung Galaxy A04s (Android 14, Exynos 850, eMMC 5.1). Release build achieves sub-second cold launch (~700–800ms) with first frame at 52ms and full dashboard readiness at 461ms.
- **Database aggregation**: `sumForMonthCombined` executes a single grouped SQLite query with native SUM aggregations, cutting monthly summary queries from 2 to 1 and eliminating heap row allocations.
- **Indexed Range Queries**: Schema v2 adds compound and single-column SQLite indexes on `transactions(occurred_at)`, `transactions(type, occurred_at)`, and `transactions(category_id)`. Measured query execution speedup on 5,000 transactions: ~9.6x (74.08ms down to 7.72ms).
- **UI Design Balance**: Rebalanced contrast across Dashboard, Transactions, Reports, Budgets, Reminders, and Add/Edit screens to eliminate purple/white saturation and introduce pastel surfaces.
- **Lazy UI Virtualization**: `TransactionsScreen` virtualizes month transactions via `ListView.builder` across day-grouped headers and transaction tiles.
- **Physical Reliability Follow-up**: Samsung Galaxy A04s cold startup verified via physical USB ADB logging and microsecond timing hooks.

## Git state

- Current branch: `perf/20-cold-start-optimization`
- Merging to `dev`
- Next milestone: iOS Preparation

## Test results (executed)

| Check | Result | Notes |
|---|---|---|
| `dart format` | PASS | Clean, 0 changes |
| `flutter analyze` | PASS | 0 issues |
| `flutter test` | PASS | 137 tests passed |
| `flutter build apk --debug` | PASS | Debug APK verified |
| `flutter build apk --profile` | PASS | Profile APK verified on device |
| `flutter build apk --release` | PASS | Release APK verified on device (sub-second launch) |



## External blockers

None. Physical device disconnected during test run; physical ADB Doze verification can be re-run on demand when USB is plugged in.

## Next autonomous action

Proceed to Milestone 17 (iOS Preparation) when instructed.
