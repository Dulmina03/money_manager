# MONEY MANAGER — CURSOR MASTER BUILD GUIDE

**Purpose:** Build the approved Money Manager application from a brand-new local folder/repository, using Cursor as the coding agent. The user is a beginner. Cursor must act as both implementation agent and patient guide.

## START HERE

1. Download and extract this starter ZIP.
2. Open the extracted `MoneyManager_Cursor_Starter` folder in Cursor (`File → Open Folder`).
3. Open `CURSOR_MASTER_BUILD_GUIDE.md` in Cursor.
4. In Cursor Agent mode, send:

> Read `CURSOR_MASTER_BUILD_GUIDE.md`, inspect every image in `design-references/`, and follow the instructions. This is a brand-new project and there is no Git repository yet. Start with Milestone 00. Guide me one small step at a time in beginner-friendly language. Do not assume I know Git, Flutter or Android development. Do not create GitHub Issues or Pull Requests. Preserve the approved Purple & Mint design. Do not move to the next manual step until I confirm.

---

## 1. Product definition — decisions already approved

Build **Money Manager**, an offline-first personal finance app. Android is the first release; iOS is a planned later release.

### Core features

- Dashboard: monthly income, expenses, available balance, budget progress, recent transactions, upcoming reminders and month-end expense estimate.
- Expenses and income: add, edit, delete, categorize, date/time, optional note.
- Custom categories: add, rename, icon/color selection, reorder and archive without destroying historical transaction data.
- Transactions: search/filter, edit/delete and **switch between List and Calendar views**. The two views must use the same data and show matching totals.
- Calendar: month navigation, markers for expense/income activity, select a day, show that day's transactions and totals, add a transaction for selected date.
- Reminders: user-defined title/message, local time, category, recurrence, enable/disable, edit/delete and optional snooze.
- Notification quick entry: user types an expense amount directly into the notification and it is saved without opening the main app UI.
- Reports: category pie/donut chart, trends and income/expense comparison.
- Budgets: monthly total and optional category budgets.
- Forecast: estimated month-end spending, clearly labelled as an estimate.
- Settings: currency (LKR default), preferences, permission help, data export.

### Reminder recurrence — required

Each reminder has its own recurrence setting, changeable during create/edit:

1. **One time** — notify once at selected date/time.
2. **Daily** — every day at chosen local time.
3. **Weekly** — choose one or more weekdays.
4. **Monthly** — choose day 1–31. If that date does not exist in a month (e.g. 31st in February), **skip that month**; do not silently shift the date.
5. **Custom** — at minimum selected weekdays; add interval options (every N days/weeks/months) only if implemented reliably. Preview the next occurrence before saving.

Display readable summaries, e.g. “Every day”, “Every Monday and Friday”, “Monthly on the 15th”. Editing recurrence must preserve message, time and category. Reschedule on edit, disable/enable, reboot and timezone changes without duplicates. Test leap years and month/year boundaries.

### Critical notification behavior

- Android: native Kotlin notification with `RemoteInput` text reply and a background-safe `BroadcastReceiver` or equivalent. Validate amount and persist it durably without launching the Flutter Activity.
- The notification reply must be idempotent; duplicate delivery/taps must not create duplicate expenses.
- Handle denied notification permission, exact-alarm access limitations and inexact fallback. Do not promise exact delivery on every device.
- iOS later: native Swift + `UNUserNotificationCenter` / `UNTextInputNotificationAction`, tested separately. Do not assume Android behavior transfers automatically.
- Release gate: on a real Android phone, receive Breakfast reminder, reply `250`, submit without opening the app, then open app and verify exactly one Breakfast expense for LKR 250 appears in Dashboard, List, Calendar and Reports.

## 2. Design — do not redesign

Inspect all files in `design-references/` before implementing UI. These are the approved visual references. Use the Purple & Mint design, not the earlier Navy & Periwinkle concept.

Initial color tokens (approximate; compare with supplied images and document final values):

| Role | HEX |
|---|---|
| Primary purple | `#7845EC` |
| Mint green | `#40DFB4` |
| Light lavender | `#DDD0F7` |
| App background | `#F5F5F8` |
| Cards | `#FFFFFF` |
| Main text | `#20202A` |
| Muted text | `#74738A` |
| Subtle borders | `#E6E5F0` |
| Error | `#EF4444` |
| Warning | `#F59E0B` |

Use clean light backgrounds, white rounded cards, restrained shadows, clear typography, purple primary actions, mint positive highlights, lavender secondary surfaces. Avoid navy-heavy themes, neon gradients, glassmorphism and generic unstyled Material screens. Support compact phones, larger text, screen readers and comfortable touch targets.

Main navigation should be simple: Home, Transactions, central Add, Reports, More. Categories, Reminders, Budgets and Settings should be easy to reach.

## 3. Recommended technology stack

- Flutter + Dart: shared cross-platform UI and application.
- Riverpod: state management.
- Drift + SQLite: local offline database.
- go_router: navigation.
- fl_chart: visualizations.
- Kotlin: Android notification scheduling and direct-reply integration.
- Swift: future iOS notification integration.
- Flutter tests, widget tests, integration tests and native tests.

Check current stable Flutter/Dart and package compatibility before adding dependencies. Do not blindly use outdated APIs. Keep business logic testable and UI-independent.

**Important architecture requirement:** Android notification receiver must work when Flutter's visible Activity is not running. Design and prove a reliable persistence bridge; do not assume Dart UI/isolate is alive. Maintain one authoritative durable data store or a documented durable native inbox that is safely reconciled. Do not mark the notification feature complete until tested on a real device.

Start offline-first: no login, backend, cloud sync, ads, bank connection, SMS reading or analytics SDK in MVP. Store money as integer minor units or another documented exact decimal representation, never binary floating-point. LKR is default; do not silently convert historical values when currency preference changes.

## 4. New project setup — no repository exists yet

Cursor must begin by checking the environment without changing it:

- `pwd`, `ls -la`
- `flutter --version`
- `flutter doctor -v`
- `dart --version`
- Java version and Android SDK/device availability
- whether current folder already has `.git` (it should not initially)

Explain each result in plain language. User is on Ubuntu. Android development/building is supported on Ubuntu; iOS builds/signing require macOS with Xcode or a suitable macOS build service.

### Create the project safely

1. Confirm the user opened the extracted starter folder in Cursor.
2. Explain what a project folder and Git repository mean.
3. Ask the user to confirm the project directory name. Suggested folder/repo name: `money-manager`.
4. Create Flutter project in the correct folder without nesting an accidental second project directory. If needed, create a sibling Flutter app folder and move/reference docs/assets carefully; explain plan before doing it.
5. Ensure design references and this guide remain inside the project.
6. Inspect `.gitignore`; never commit build output, secrets, keystores, passwords, local SDK paths or private financial data.
7. Only after user approval, initialize Git in Cursor's Source Control UI or with a clearly explained command if UI is unavailable.
8. Create initial baseline commit only after user reviews staged files.

Do not create or publish a GitHub repository unless user asks. A local Git repository is enough to begin.

## 5. Beginner Git workflow — branches and commits only

No GitHub Issues and no Pull Requests. Use `main` plus short-lived feature branches. User performs Git actions; Cursor explains them and never stages/commits/merges/pushes without explicit approval.

### Initial setup

- In Cursor, open Source Control (branch/source-control icon).
- If no repository exists, choose **Initialize Repository** when ready.
- Confirm branch is `main`.
- Review `.gitignore`.
- Stage intended project files, inspect diffs, enter commit message and click Commit.
- Optional remote/GitHub setup can wait; do not require it.

### Every feature/milestone

1. Before coding, ask user to create branch from `main` using Source Control branch menu or Command Palette.
2. Use names like `feat/02-design-system`, `feat/03-database`.
3. Cursor implements only that milestone and runs tests.
4. Cursor explains exactly which files changed and what to inspect.
5. User reviews diffs in Source Control, stages intended files and commits using proposed message.
6. User switches to `main`, chooses **Git: Merge Branch...**, selects completed branch, and confirms merge.
7. Run tests on main. Do not delete branches until user approves.
8. No PRs/issues. Do not force push, rebase, reset, discard, stash or rewrite history without explicit explanation and approval.

Suggested branches/commits:

| Milestone | Branch | Commit |
|---|---|---|
| Bootstrap | `chore/01-project-bootstrap` | `chore: initialize Flutter money manager` |
| Design | `feat/02-design-system` | `feat: add approved purple mint design system` |
| Database | `feat/03-database` | `feat: implement local database` |
| Categories | `feat/04-categories` | `feat: add customizable categories` |
| Entry | `feat/05-expense-entry` | `feat: implement expense and income entry` |
| Transactions | `feat/06-transactions` | `feat: add transaction history` |
| Calendar | `feat/07-calendar-view` | `feat: add calendar transaction view` |
| Dashboard | `feat/08-dashboard` | `feat: build financial dashboard` |
| Reports | `feat/09-reports` | `feat: add financial reports and charts` |
| Budgets | `feat/10-budgets-forecast` | `feat: add budgets and monthly forecast` |
| Reminders | `feat/11-reminders` | `feat: add customizable reminder schedules` |
| Direct reply | `feat/12-notification-reply` | `feat: save expenses from notification replies` |
| Reliability | `test/13-reliability` | `test: verify reminders and background saving` |
| Settings | `feat/14-settings-export` | `feat: add settings and data export` |
| Android beta | `chore/15-android-release` | `chore: prepare Android beta` |
| iOS later | `feat/16-ios-notifications` | `feat: add iOS text reply notifications` |

## 6. Cursor agent behavior — required

At the start of every session:

1. Read this guide, `AGENT_PROGRESS.md` if present, `docs/decisions.md` if present, design images, project files and Git status.
2. Find first incomplete milestone.
3. Explain current step in simple English (under 120 words): what, why, what agent will do, what user must do.
4. Work in small, reversible changes.
5. Run checks and report actual outcomes; never invent test results.
6. Stop for user-controlled Git operations and provide exact UI instructions.
7. Update `AGENT_PROGRESS.md` after each verified milestone.

After every milestone, use this format:

```text
✅/⚠️ STEP [ID] — [simple title]
What I changed: [short summary]
Checks: [exact commands and PASS/FAIL/NOT RUN]
What you should see: [observable result]
YOUR NEXT ACTION:
  1. [one or two precise clicks/actions]
  2. [what success looks like]
Git: [branch, files, suggested commit message]
When done, reply: “[short confirmation]”
Next step: [ID + goal]
```

Give one small manual action at a time and wait for confirmation. User is a beginner. Do not ask them to paste outputs into ChatGPT; work inside Cursor. If an error occurs, diagnose it and give recovery steps. Do not claim a feature works until tested.

Maintain:
- `AGENT_PROGRESS.md`: milestone status, branch, files, tests, blockers, next action, device tests and UI fidelity.
- `docs/decisions.md`: architecture decisions and reasons.
- `docs/design-tokens.md`: final colors, typography, spacing and component rules.
- `docs/test-matrix.md`: actual devices/OS versions and pass/fail status.
- `README.md`: setup and run instructions.

## 7. Development milestones

### 00 — Environment and orientation
Check tools, versions, device and folder. Explain Flutter, Dart, APK, emulator, Git and repository in simple terms. Inspect all design references. Identify setup blockers. Do not change system settings/install software without explaining and obtaining user approval.

### 01 — Flutter scaffold and local Git baseline
Create Flutter project in correct folder, README, `.gitignore`, tests and progress file. Run `flutter analyze`, `flutter test`, debug build and launch on emulator/device if available. Guide user through initial Git repository and baseline commit.

### 02 — Design system and navigable screen shells
Build theme, reusable components and routes for Dashboard, Add, Transactions, Categories, Reminders, Reports, Budgets, Settings. Compare screenshots to approved references. No dummy values presented as real user data.

### 03 — SQLite/Drift data layer
Transactions, categories, reminders, budgets, preferences; schema migrations, indexes, exact money representation and repository tests. Verify persistence after restart.

### 04 — Custom categories
CRUD, reorder, archive, icons/colors, history preservation and tests.

### 05 — Expense/income entry
Fast amount entry, category, date/time, note, validation, undo and persistence.

### 06 — Transactions List
Date grouping, search, filters, edit/delete, accurate totals and pagination if needed.

### 07 — Calendar view
List/Calendar toggle, persistent view preference, month navigation, daily markers, selected-day detail, daily totals and add-on-selected-date. Verify list/calendar data and totals match, leap years and year boundaries.

### 08 — Dashboard
Real database totals, month selector, recent transactions, budget status and forecast preview.

### 09 — Reports
Real pie/donut and trend charts, category breakdown and income/expense comparison. Verify chart sums against database queries.

### 10 — Budgets and forecast
Monthly/category budgets, thresholds and transparent month-end estimate. Suggested baseline: month-to-date expense / elapsed days × days in month. Clearly label as estimate and handle zero-data cases.

### 11 — Reminders and recurrence
Reminder create/edit/delete, title/message, local time, category, one-time/daily/weekly/monthly/custom recurrence, schedule preview, enable/disable, permissions and native scheduling. Monthly missing dates skip that month. Test recurrence and rescheduling.

### 12 — Notification inline expense reply (critical)
Kotlin `RemoteInput`, background receiver, durable persistence, idempotency, amount validation and retry/error handling. Real-device test: Breakfast reminder at configured time, reply `250`, submit without opening app, then verify exactly one LKR 250 expense in app and reports. If no physical test, mark NOT VERIFIED.

### 13 — Reliability
Test OS versions/devices available, notification permissions, exact/inexact alarms, Doze, reboot, app process killed, timezone changes, duplicate replies, malformed amounts, accessibility, compact screen and large text. Record actual results.

### 14 — Settings and export
Currency preference, permission help, CSV/JSON export and privacy/data handling. No secrets or personal data in logs.

### 15 — Android beta
Versioning, signing guidance (never commit keystore), release APK/AAB, install and upgrade tests, user guide and release checklist.

### 16 — iOS later
Requires Mac/Xcode or suitable macOS CI and iPhone testing. Swift UserNotifications text input action and native persistence. Validate independently; do not claim parity until tested.

## 7.1 Quality gates

Every milestone: run formatter, `flutter analyze`, focused `flutter test`, and relevant build. Add tests for money precision, month/year/leap-year boundaries, category archive, migrations, list/calendar reconciliation, forecast math, recurrence, duplicates, permission denial and background reply. Mark unavailable hardware tests `NOT RUN`, not PASS.

No app can guarantee identical performance/timing on every Android phone. Optimize for broad Android compatibility, low-memory devices, indexed/paginated data, low background usage and responsive UI. Exact alarms and background behavior are governed by Android/iOS and device policies.

## 8. Official docs to verify current APIs

- Flutter install: https://docs.flutter.dev/get-started/install
- Flutter platform channels: https://docs.flutter.dev/platform-integration/platform-channels
- Android notification reply: https://developer.android.com/develop/ui/views/notifications/build-notification#reply-action
- Android alarms: https://developer.android.com/develop/background-work/services/alarms
- Android exact alarm changes: https://developer.android.com/about/versions/14/changes/schedule-exact-alarms
- Apple text input notification action: https://developer.apple.com/documentation/usernotifications/untextinputnotificationaction

Check current docs and package compatibility at implementation time. Do not assume APIs from memory.

## 9. Immediate instruction

**Start at Milestone 00.** Inspect the starter files and environment, explain the first setup action, and wait for the user's confirmation. Do not scaffold, initialize Git or install packages before explaining what will happen. The user should always know the next simple action and should never need to return to ChatGPT for routine next-step guidance.
