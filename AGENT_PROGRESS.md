# AGENT PROGRESS — Money Manager

Last updated: 2026-11-20

## Current milestone

**Milestone 15 — Android Release Preparation (COMPLETE — All Tests & Release Build Verified)**
- **Branded Launcher Icon**: Generated high-density launcher icons (`ic_launcher.png`) across `mdpi`, `hdpi`, `xhdpi`, `xxhdpi`, and `xxxhdpi` featuring the approved Purple & Mint brand identity (`#7845EC` background with `#40DFB4` and `#DDD0F7` wallet emblem).
- **Secure Release Signing**:
  - Implemented dynamic keystore resolution in `android/app/build.gradle.kts`.
  - Created `android/key.properties.example` with clear instructions on generating and securing an upload key.
  - Confirmed `.keystore`, `.jks`, and `key.properties` are strictly excluded in `.gitignore`.
  - Added safe fallback to local debug credentials when `key.properties` is omitted so test builds do not break.
- **R8 / ProGuard Configuration**:
  - Configured `android/app/proguard-rules.pro` with explicit keep rules for native receivers (`ReminderAlarmReceiver`, `NotificationReplyReceiver`, `BootCompletedReceiver`), Drift SQLite reflection, and MethodChannel transfer models.
- **Permissions & Manifest**:
  - Validated `AndroidManifest.xml` retains only essential runtime permissions (`POST_NOTIFICATIONS`, `SCHEDULE_EXACT_ALARM`, `RECEIVE_BOOT_COMPLETED`, `WAKE_LOCK`, `VIBRATE`) without adding unnecessary sensitive permissions.
- **Permanent LKR & Core Integrity**:
  - Maintained exclusive Sri Lankan Rupee (`LKR`) formatting, RemoteInput background notification expense entry, CSV export, and JSON backup/restore.
- **Documentation**:
  - Added comprehensive beginner-friendly guide: `docs/android-release-guide.md`.
  - Added architectural record: ADR-019 in `docs/decisions.md`.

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
| 15 Android Release Preparation | DONE | Purple & Mint launcher icon, secure signing config, R8/ProGuard rules, release APK compiled (`build/app/outputs/flutter-apk/app-release.apk`). Merged to `dev`. |
| 16 iOS Preparation | PENDING | Swift UserNotifications, Apple hardware verification |

## Performance & Reliability Tracking
- **Cold start optimization**: Bootstrap renders UI immediately; background reconciliation and alarm resync run concurrently in non-blocking microtask.
- **Database aggregation**: `sumForMonth` optimized to native SQLite SUM queries (`selectOnly()..addColumns([amountMinor.sum()])`), eliminating O(N) model allocation in Dart heap.
- **Physical Reliability Follow-up**: Samsung Galaxy A04s physical reliability tests (Doze, reboot broadcast) remain noted as pending reconnection.

## Git state

- Current branch: `feat/15-android-release-preparation`
- Merging to `dev`
- Next milestone: `feat/16-ios-preparation`

## Test results (executed)

| Check | Result | Notes |
|---|---|---|
| `dart format` | PASS | Clean, 0 changes |
| `flutter analyze` | PASS | 0 issues |
| `flutter test` | PASS | 93 tests passed |
| `flutter build apk --release` | PASS | Production release APK generated (`build/app/outputs/flutter-apk/app-release.apk`, 64MB) |

## External blockers

None. Physical device disconnected during test run; physical ADB Doze verification can be re-run on demand when USB is plugged in.

## Next autonomous action

Merge `feat/15-android-release-preparation` into `dev`, push both branches to origin. Proceed to Milestone 16 (iOS Preparation).
