# Money Manager

Offline-first personal finance app for Android (iOS later). Track income and expenses, set budgets, view reports, and log spending from reminder notifications — without mandatory login or internet.

## Features (planned / in progress)

- Dashboard with balance, income, expenses, budgets and forecasts
- Expense and income entry with categories
- Transaction list and calendar views
- Custom categories, budgets and reports
- Reminder recurrence (one-time, daily, weekly, monthly, custom)
- Direct expense entry from Android notifications
- Local SQLite storage, CSV/JSON export
- Default currency: LKR

## Technology

- Flutter / Dart
- Riverpod
- Drift (SQLite)
- go_router
- fl_chart
- Kotlin (Android notification reply)

## Design

Approved **Purple & Mint** visual system. See `design-references/` and `docs/design-tokens.md`.

## Getting started

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

More detail: `docs/SETUP.md`.

## Project structure

```text
lib/
  app/           # App bootstrap and navigation shell
  core/          # Theme, routing, database, utilities
  features/      # Dashboard, transactions, categories, …
  shared/        # Reusable widgets and models
```

## Git branches

- `main` — stable releases
- `dev` — active development
- `feature/*` — short-lived feature work

## Documentation

- `.cursor/rules/project.mdc` — controlling development instructions
- `AGENT_PROGRESS.md` — current status for the coding agent
- `docs/ROADMAP.md` — milestone plan
- `docs/decisions.md` — architecture decisions
- `docs/design-tokens.md` — colors and UI rules
- `docs/test-matrix.md` — verification status
- `docs/SETUP.md` — environment help
