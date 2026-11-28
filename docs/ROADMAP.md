# Development Roadmap — Money Manager

Authority: `.cursor/rules/project.mdc`. Where older guides conflict, this roadmap and project.mdc win.

## Milestone sequence

| ID | Name | Goal |
|---|---|---|
| 00 | Environment inspection | Verify Ubuntu, Flutter, Dart, Android SDK, Git, design assets |
| 01 | Project initialization | Flutter app, deps, structure, main/dev Git, build verify |
| 02 | Design system | Purple & Mint theme, components, navigation shell |
| 03 | Database | Drift/SQLite models, migrations, repositories, tests |
| 04 | Categories | Defaults, CRUD, icons/colors, reorder, archive |
| 05 | Transaction entry | Expense/income create, edit, delete, validation |
| 06 | Transaction list | Search, filter, sort, monthly totals |
| 07 | Calendar | Month nav, markers, day detail, add for selected date |
| 08 | Dashboard | Live totals, recent txns, budget/forecast summaries |
| 09 | Reports | Charts, category breakdown, trends, date filters |
| 10 | Budgets and forecast | Monthly/category budgets, month-end estimate |
| 11 | Reminder management | Full recurrence suite + scheduling preview |
| 12 | Android notification entry | Kotlin RemoteInput, background persist, idempotency |
| 13 | Reliability | Reboot, permissions, timezone, duplicates, regressions |
| 14 | Settings and export | Currency, preferences, CSV/JSON export |
| 15 | Android release prep | Identity, icon, permissions, release build, device tests |
| 16 | iOS preparation | Native text-input notifications; requires Mac + device |

## Reminder recurrence (from addendum + project.mdc)

Each reminder independently supports: One time, Daily, Weekly (multi-weekday), Monthly (1–31, skip missing days), Custom (weekdays + reliable intervals). Show readable summaries and next-occurrence preview.

## Notification release gate

Physical Android phone required. Breakfast reminder → reply `250` without opening app → exactly one LKR 250 expense visible in dashboard, list, calendar, and reports.

## Quality gate (every milestone)

1. `dart format`
2. `flutter analyze`
3. Relevant `flutter test`
4. Fix failures
5. Update docs
6. Commit, merge to `dev`, push
