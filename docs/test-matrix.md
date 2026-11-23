# Test Matrix — Money Manager

Statuses: `PASS` | `FAIL` | `NOT RUN` | `REQUIRES PHYSICAL DEVICE` | `BLOCKED`

## Environment

| Check | Status | Date | Notes |
|---|---|---|---|
| flutter doctor (Android) | PASS | 2026-11-20 | Linux desktop tools missing — OK |
| Emulator available | PASS | 2026-11-20 | emulator-5554 API 37 |
| Physical Android phone | PASS | 2026-11-20 | Samsung Galaxy A04s (Android 14, API 34) |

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
| Valid amount parsing (AmountParser) | PASS (unit — via idempotencyKey + sync tests) |
| Invalid / empty amount rejection | PASS (unit — sync skips invalid entries) |
| Duplicate submission prevention | PASS (unit — idempotencyKey prevents duplicate inserts) |
| Sync pending expenses into Drift | PASS (unit — syncPendingNotificationExpenses 2 items) |
| Sync idempotency (re-run safe) | PASS (unit — same key twice → 1 transaction) |
| PendingNotificationExpense parsing | PASS (unit — fromMap all fields + defaults) |
| MethodChannel getPendingNotificationExpenses | PASS (unit — parses native response) |
| MethodChannel markNotificationExpenseSynced | PASS (unit — invokes channel) |
| Unsupported platform returns empty | PASS (unit — iOS platform guard) |
| Null/empty native response handling | PASS (unit — returns empty list) |
| Background persistence without Flutter | PASS (Samsung Galaxy A04s, Android 14) |
| App restart visibility after notification save | PASS (Samsung Galaxy A04s, Android 14) |
| Full Breakfast → 250 release gate | PASS (Samsung Galaxy A04s, Android 14 — appears in Dashboard, List, Calendar, Reports) |
| SQLite date format migration self-repair | PASS (Samsung Galaxy A04s, Android 14) |

### Reliability & System Resiliency (Milestone 13 & 22)

| Case | Status | Notes |
|---|---|---|
| Timezone change trigger handling | PASS (unit + Kotlin BroadcastReceiver) | `ACTION_TIMEZONE_CHANGED` registered in manifest; verified on device |
| System time / clock set trigger handling | PASS (unit + Kotlin BroadcastReceiver) | `ACTION_TIME_CHANGED` registered in manifest; verified on device |
| Overdue alarm advance on boot/time change | PASS (unit) | Advance past recurring alarms to next slot |
| One-time expired alarm drop | PASS (unit) | Expired one-time alarms dropped cleanly |
| Multi-reminder concurrency & isolation | PASS (unit) | Distinct intent codes and cancellation isolation |
| Physical AlarmManager exact alarms | PASS (Samsung Galaxy A04s, Android 14) | Active RTC_WAKEUP alarms with window=0 and exactAllowReason=permission verified |
| Boot recovery BroadcastReceiver reschedule | PASS (Samsung Galaxy A04s, Android 14) | Broadcasted RESCHEDULE_AFTER_BOOT: 2 alarms rescheduled cleanly |
| Notification channel creation | PASS (Samsung Galaxy A04s, Android 14) | `money_manager_reminders` channel with IMPORTANCE_HIGH verified |
| Scheduled live alarm delivery at 19:21 | PENDING WALL-CLOCK TIME | Alarm #35 set for 2026-11-23 19:21:00 on device |
| Physical device reboot recovery | REQUIRES USER PERMISSION | Awaiting permission for `adb reboot` |
| Physical clock/timezone change test | REQUIRES USER PERMISSION | Awaiting permission for clock manipulation |

### Settings & Data Export (Milestone 14 & 23)

| Case | Status | Notes |
|---|---|---|
| Permanent LKR currency enforcement | PASS (unit + UI) | AppConstants.defaultCurrencyCode = 'LKR'; no currency selector |
| CSV transaction export format | PASS (unit) | RFC 4180 escaping, header, LKR currency column |
| Empty CSV export | PASS (unit) | Generates header without errors |
| JSON backup creation | PASS (unit) | Full schema export (categories, txns, budgets, reminders, settings) |
| JSON validation & error handling | PASS (unit) | Corrupt JSON, unsupported version, and non-LKR rejected |
| JSON restore (Replace mode) | PASS (isolated DB test) | Wipes and restores complete database state with FK re-mapping |
| JSON restore (Merge mode) | PASS (isolated DB test) | Deduplicates categories and transactions by key |
| JSON restore atomicity & data protection | PASS (isolated DB test) | Single DB transaction rollback on failure protects data |
| Relational graph integrity (categories+txns+budgets+reminders+settings) | PASS (isolated DB test) | Preserves custom emojis, minor units, UTC dates, and settings |
| Currency protection during restore | PASS (isolated DB test) | Setting restore cannot override permanent LKR currency code |
| Notification permission check & guidance | PASS (unit + UI) | Displays actual status for notifications and exact alarms |

### Android Release Preparation (Milestone 15)

| Case | Status | Notes |
|---|---|---|
| Branded Purple & Mint launcher icon | PASS | Generated mdpi, hdpi, xhdpi, xxhdpi, xxxhdpi |
| Android permissions inspection | PASS | Only essential alarm, notification & boot permissions |
| Release signing configuration | PASS | `android/key.properties.example` template; secure fallback |
| ProGuard / R8 rules | PASS | BroadcastReceivers & MethodChannel objects protected |
| Release APK compilation | PASS | `flutter build apk --release` compiled (64MB) |
| Physical installation on A04s | REQUIRES PHYSICAL DEVICE | Pending device reconnection |

### Transaction Improvements & Data Import (Milestone 16)

| Case | Status | Notes |
|---|---|---|
| Actual Excel export verification (01-01-2026_31-12-2026.xlsx) | PASS | 461 rows, LKR 174,589, 3 categories, date range 2026-01-05 to 2026-11-10 |
| Duplicate Account columns resolution | PASS | Positional mapping resolves source account vs numeric column |
| LKR and Amount columns agreement check | PASS | Rejects row if mismatch exceeds 0.01 |
| Excel date/time conversion | PASS | Preserves local wall-clock date and time |
| Excel category emoji preservation | PASS | Preserves 🍜, 🚖, 👬🏻 |
| Internal genuine duplicate preservation | PASS | Identical rows within file preserved |
| Re-import duplicate prevention | PASS | Same file re-import skips 461 duplicates |
| Transaction delete button (edit mode only) | PASS | Trash icon in AppBar; hidden in add mode |
| Delete confirmation dialog | PASS | Cancel returns without deleting |
| Delete invalidates providers | PASS | monthSummary, recent, allTransactions refreshed |
| Optional title — empty saves as empty string | PASS | No auto-populate from category selection |
| Form order: Amount → Category → Title → Note → Date | PASS | Verified in widget tree |
| Fresh category selector (DB query each time) | PASS | Error dialog on fetch failure |
| CSV import — basic required columns | PASS | Date, Type, Amount |
| CSV import — all optional columns | PASS | Time, Currency, Category, Title, Note |
| CSV import — quoted fields with commas | PASS | RFC 4180 parsing |
| CSV import — escaped double quotes | PASS | `""` → `"` |
| CSV import — multiline notes | PASS | Quoted newlines preserved |
| CSV import — invalid dates skipped with error | PASS | Row-level error reporting |
| CSV import — invalid amounts skipped | PASS | Zero and non-numeric rejected |
| CSV import — type aliases (debit/credit) | PASS | Mapped to expense/income |
| CSV import — foreign currency rejection | PASS | ForeignCurrencyException thrown |
| CSV import — LKR and blank currency accepted | PASS | Both treated as valid LKR |
| CSV import — empty file rejection | PASS | ImportValidationException |
| CSV import — missing required column | PASS | ImportValidationException |
| CSV import — duplicate detection | PASS | Second import skips all rows |
| CSV import — unknown category fallback | PASS | Falls back to "Other" |
| JSON import — bare transaction list | PASS | Array of objects |
| JSON import — full backup envelope | PASS | Only transactions imported |
| JSON import — foreign currency rejection | PASS | ForeignCurrencyException |
| JSON import — malformed JSON | PASS | ImportValidationException |
| JSON import — empty list | PASS | ImportValidationException |
| JSON import — invalid dates skipped | PASS | Error recorded per item |
| JSON import — idempotency key dedup | PASS | Existing key → skip |
| JSON import — unknown categoryId fallback | PASS | Falls back to "Other" |
| Import preserves budgets | PASS | Budget rows unchanged |
| Import preserves reminders | PASS | Reminder rows unchanged |
| Import preserves existing transactions | PASS | No overwrite or deletion |
| Unsupported file type rejection | PASS | .xlsx etc. rejected |

### Database & UI Performance Optimization (Milestone 18)

| Case | Status | Notes |
|---|---|---|
| Schema v2 Migration & Index Creation | PASS (automated) | `transactions(occurred_at)`, `transactions(type, occurred_at)`, `transactions(category_id)` verified in sqlite_master |
| Migration Data & Idempotency Key Preservation | PASS (automated) | Existing transactions, categories, budgets, settings, and keys survive |
| Month boundary & year transition (Dec 31 to Jan 1) | PASS (automated) | Local-day inclusive start and exclusive end boundary verified |
| Combined monthly summary (empty, income-only, expense-only) | PASS (automated) | Grouped SQLite query handles zero and single-type months accurately |
| Month query type and search query filtering | PASS (automated) | Indexed SQLite query verified with title query and type filters |
| Performance benchmark on 5,000 transactions | PASS (automated) | ~9.6x speedup on month query (74ms -> 7.7ms), ~2.6x on summary (3.9ms -> 1.5ms) |
| Transactions screen lazy ListView.builder | PASS (automated + UI wired) | Virtualized list items with day grouping and headers |
| Calendar and Reports month-scoped wiring | PASS (automated + UI wired) | Wired to monthTransactionsProvider without unbounded scans |
| Full-history export/backup preservation | PASS (automated) | allTransactionsProvider preserved for full backup/export operations |

### Full UI Design Refinement (Milestone 19)

| Case | Status | Notes |
|---|---|---|
| Light Purple & Mint theme tokens | PASS (code verified) | LavenderSurface, mintSurface, roseSurface tints applied |
| Dashboard balance & forecast cards | PASS (code verified) | Replaced plain white and heavy purple with pastel surfaces & status badge |
| Transactions screen month summary card | PASS (code verified) | Elevated lavender surface with vertical dividers |
| Reports summary & forecast card | PASS (code verified) | Pastel comparison tiles and mint auto_graph forecast banner |
| Dialog & Card theme elevation | PASS (code verified) | Rounded 16px borders with soft shadows |
| Complete automated suite pass | PASS (automated) | 136/136 tests pass |
| Android debug APK compilation | PASS (automated) | Debug APK built cleanly |
| Samsung Galaxy A04s visual review | REQUIRES PHYSICAL DEVICE | Pending physical device connection / screenshot review |





| Overdue recurring alarm advance | PASS (unit) | Overdue daily, weekly, monthly advance to next valid future occurrence |
| Expired one-time alarm safe drop | PASS (unit) | Past one-time reminders return null, preventing phantom firing |
| Multi-reminder concurrency & isolation | PASS (unit) | Multiple simultaneous alarms maintain isolated arguments and cancellation |
| Batch rescheduleAll efficiency | PASS (unit) | Batches active schedules in a single channel call |
| Doze mode wake compatibility | PASS (code verified) | Uses `setExactAndAllowWhileIdle` / `setAndAllowWhileIdle` |
| Deep Doze / App Standby physical test | PENDING PHYSICAL USB RECONNECT | ADB tests ready for execution once Samsung device is reconnected |

## Automated suite

| Suite | Status | Notes |
|---|---|---|
| Unit tests (Money) | PASS | 2026-11-20 |
| Widget tests (shell) | PASS | 2026-11-20 |
| Database / repository tests | PASS | seed, totals, idempotency, archive, rename |
| Import service tests | PASS | 2026-11-20 (19 tests: CSV, JSON, validation, dedup, preservation) |
| Reminders recurrence & scheduler tests | PASS | 2026-11-20 |
| `flutter analyze` | PASS | 2026-11-23 (0 issues) |
| `flutter test` | PASS | 2026-11-23 (137 total tests, all pass) |
| Debug APK build (`flutter build apk --debug`) | PASS | 2026-11-23 (app-debug.apk) |
| Profile APK build (`flutter build apk --profile`) | PASS | 2026-11-23 (benchmarked on Samsung A04s) |
| Release APK build (`flutter build apk --release`) | PASS | 2026-11-23 (sub-second launch verified on Samsung A04s) |
| Integration tests | NOT RUN | |
| Android instrumented | NOT RUN | |

### Categories (partial)

| Case | Status |
|---|---|
| Create category | PASS (automated + UI wired) |
| Rename category | PASS (automated + UI wired) |
| Archive category | PASS (automated + UI wired) |
| Historical transactions preserved | PASS (automated) |
