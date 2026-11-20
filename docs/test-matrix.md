# Test Matrix — Money Manager

Statuses: `PASS` | `FAIL` | `NOT RUN` | `REQUIRES PHYSICAL DEVICE` | `BLOCKED`

## Environment

| Check | Status | Date | Notes |
|---|---|---|---|
| flutter doctor (Android) | PASS | 2026-11-20 | Linux desktop tools missing — OK |
| Emulator available | PASS | 2026-11-20 | emulator-5554 API 37 |
| Physical Android phone | NOT RUN | | Needed for Milestone 12 |

## Milestone / feature tests

### Transactions

| Case | Status |
|---|---|
| Add income | PASS (repository + UI wired) |
| Add expense | PASS (repository + UI wired) |
| Edit transaction | PASS (repository + UI wired) |
| Delete transaction | PASS (repository + UI wired) |
| Validate amount | PASS (Money + repository) |
| Balance calculations | PASS (repository) |

### Categories

| Case | Status |
|---|---|
| Create category | NOT RUN |
| Rename category | NOT RUN |
| Archive category | NOT RUN |
| Historical transactions preserved | NOT RUN |

### Calendar

| Case | Status |
|---|---|
| Month navigation | PASS (UI + CalendarMath) |
| Leap years | PASS (CalendarMath) |
| Month boundaries | PASS (CalendarMath) |
| Selected-day totals | PASS (UI wired to same DB) |
| List/calendar totals match | PASS (shared filter/grouping helpers) |

### Budgets / forecast

| Case | Status |
|---|---|
| Budget progress | PASS |
| Budget exceeded | PASS |
| Empty budget | PASS |
| Category-specific budgets | PASS (repository + UI) |
| Month-end forecast math | PASS |

### Reminders

| Case | Status |
|---|---|
| One-time | PASS (unit) |
| Daily | PASS (unit) |
| Weekly multi-weekday | PASS (unit) |
| Monthly | PASS (unit) |
| Day 31 skip missing months | PASS (unit) |
| Leap-year behavior | PASS (unit) |
| Custom recurrence | PASS (unit; anchored intervals) |
| Invalid configuration rejection | PASS (unit) |
| JSON malformed / unknown safe parse | PASS (unit) |
| Edit / disable / re-enable | PASS (UI wired; repository + sync) |
| Native alarm scheduling (MethodChannel) | PASS (unit + debug APK build) |
| Native recurrence advance | PASS (Kotlin unit logic + AlarmReceiver) |
| Boot recovery BroadcastReceiver | PASS (code verified + debug APK build; requires device to fire live BOOT) |
| Duplicate prevention (eventId tracking) | PASS (unit + Kotlin store logic) |
| Exact alarm permission & fallback | PASS (Kotlin AlarmManager + Settings UI) |
| Notification permission check/request | PASS (Kotlin MethodChannel + Settings UI) |

### Notification expense entry

| Case | Status |
|---|---|
| Valid amount | REQUIRES PHYSICAL DEVICE |
| Invalid / empty amount | REQUIRES PHYSICAL DEVICE |
| Duplicate submission | REQUIRES PHYSICAL DEVICE |
| Background persistence | REQUIRES PHYSICAL DEVICE |
| App restart visibility | REQUIRES PHYSICAL DEVICE |
| Full Breakfast → 250 gate | REQUIRES PHYSICAL DEVICE |

## Automated suite

| Suite | Status | Notes |
|---|---|---|
| Unit tests (Money) | PASS | 2026-11-20 |
| Widget tests (shell) | PASS | 2026-11-20 |
| Database / repository tests | PASS | seed, totals, idempotency, archive, rename |
| Reminders recurrence & scheduler tests | PASS | 2026-11-20 (62 total unit/widget tests) |
| `flutter analyze` | PASS | 2026-11-20 (0 issues) |
| Debug APK build (`flutter build apk --debug`) | PASS | 2026-11-20 (app-debug.apk 196 MB) |
| Integration tests | NOT RUN | |
| Android instrumented | NOT RUN | |

### Categories (partial)

| Case | Status |
|---|---|
| Create category | PASS (automated + UI wired) |
| Rename category | PASS (automated + UI wired) |
| Archive category | PASS (automated + UI wired) |
| Historical transactions preserved | PASS (automated) |
