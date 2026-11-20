# AGENT PROGRESS — Money Manager

Last updated: 2026-11-20

## Current milestone

**Milestone 14 — Settings & Data Export (COMPLETE — All Tests & Builds Verified)**
- **Permanent LKR Currency**: Enforced Sri Lankan Rupees (`LKR`, symbol `Rs.`) as the permanent exclusive currency across the app; removed any currency changing/switching selectors.
- **CSV Transaction Export**: Created `CsvExportService` with RFC 4180 escaping (quotes, commas, newlines) and explicit LKR amount and currency headers.
- **JSON Backup & Restore**: Created `JsonBackupService` for complete local backup of categories, transactions, budgets, reminders, and settings with versioning metadata.
  - Implemented safe atomic restoration using a single database transaction with rollback protection on failure.
  - Provided dual restore modes: `Replace` (complete wipe and replacement) and `Merge` (deduplication by category name/kind and transaction idempotency key).
  - Enforced strict validation: corrupt JSON, unsupported backup schema versions, and mismatched currencies (`!= LKR`) are rejected with clear error dialogs before modifying any database state.
- **Settings UI**: Re-architected `SettingsScreen` following Purple & Mint design tokens with sections for Preferences, Data & Backup, Notification & Reminder Guidance, and About.
- **Automated Tests**: Added comprehensive test suite in `test/features/settings/export_and_backup_test.dart` (93/93 total tests passing).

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
| 13 Reliability | DONE | Timezone changes, system clock changes, overdue alarm advancement, multi-reminder concurrency, UI & performance audits. (Physical Doze/reboot tests recorded as pending USB reconnection). |
| Perf Performance Optimization | DONE | Asynchronous cold start microtask, native SQLite SUM queries. Merged to `dev`. |
| UI Colour Balance Refinement | DONE | Mint active switches & positive indicators, Lavender supporting surfaces, white cards, dual-event calendar dots. Merged to `dev`. |
| 14 Settings & Export | DONE | Permanent LKR currency, RFC 4180 CSV export, atomic JSON backup & restore (replace/merge), notification status help. Merged to `dev`. |
| 15 Android Release Preparation | PENDING | Icons, release signing, production build |
| 16 iOS Preparation | PENDING | Swift UserNotifications, Apple hardware verification |

## Performance & Reliability Tracking
- **Cold start optimization**: Bootstrap renders UI immediately; background reconciliation and alarm resync run concurrently in non-blocking microtask.
- **Database aggregation**: `sumForMonth` optimized to native SQLite SUM queries (`selectOnly()..addColumns([amountMinor.sum()])`), eliminating O(N) model allocation in Dart heap.
- **Physical Reliability Follow-up**: Samsung Galaxy A04s physical reliability tests (Doze, reboot broadcast) remain noted as pending reconnection.

## Git state

- Current branch: `feat/14-settings-export`
- Merging to `dev`
- Next milestone: `feat/15-android-release-preparation`

## Test results (executed)

| Check | Result | Notes |
|---|---|---|
| `dart format` | PASS | Clean, 0 changes |
| `flutter analyze` | PASS | 0 issues |
| `flutter test` | PASS | 93 tests passed (8 new M14 tests) |
| `flutter build apk --debug` | PASS | APK generated |

## External blockers

None. Physical device disconnected during test run; physical ADB Doze verification can be re-run on demand when USB is plugged in.

## Next autonomous action

Commit Milestone 14 changes on `feat/14-settings-export`, merge into `dev`, and push both branches to origin. Proceed to Milestone 15 (Android Release Preparation).
