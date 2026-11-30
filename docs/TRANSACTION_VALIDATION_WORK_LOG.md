# Transaction Validation & Reliability Work Log

## Status
- Branch: `feature/transaction-validation-reliability`
- Base: `dev` (`0838ebb`)
- Pull Request: https://github.com/Dulmina03/money_manager/pull/4 (`OPEN`, targeting `dev`)
- Commits:
  - `81d2b17` — `fix(transactions): improve form validation, missing-item handling, and summary invalidation`
  - `5d485f0` — `docs: add transaction validation and reliability work log`
- GitHub Actions CI: No workflow runs triggered on `feature/transaction-validation-reliability` because `.github/workflows/flutter-ci.yml` is currently on `feature/theme-mode-preference` (PR #3, `OPEN`) and not yet merged into `dev`.
- Last updated: 2026-11-30

## Problem Discovered
1. `AddTransactionScreen` showed only a single bottom error banner (`_error`) on save, stopping on the first invalid field and never clearing errors on input edits or type changes.
2. `AddTransactionScreen._loadExisting` silently rendered an empty form when editing a non-existent/deleted `transactionId`, allowing a no-op save.
3. `AddTransactionScreen` only invalidated `monthSummaryProvider` for `DateTime.now()` rather than the transaction's `_occurredAt` month and `_initialOccurredAt` month.
4. `AddTransactionScreen` lacked `mounted` guards after `showTimePicker` and `showDialog`, and lacked `_saving` protection on `_confirmDelete`.
5. `TransactionRepository.update` did not validate `type` (`'expense'` / `'income'`), unlike `TransactionRepository.create`.

## Improvement Implemented
- `lib/features/transactions/data/transaction_repository.dart`: Added `type` validation (`'expense'` / `'income'`) in `update()`.
- `lib/features/transactions/presentation/add_transaction_screen.dart`:
  - Added inline `errorText` validation for both Amount (`_amountError`) and Category (`_categoryError`), evaluated together on save and cleared immediately on input/selection/type change.
  - Added `_notFound` state when editing a missing transaction ID, displaying a clear message and `Go Back` action.
  - Added `_invalidateAffectedProviders()` covering `_occurredAt`, `_initialOccurredAt`, and current month summaries.
  - Added `mounted` guards after async pickers/dialogs and `_saving` guard on `_confirmDelete`.
- `test/features/transactions/transaction_repository_test.dart`: Added unit tests verifying `update()` rejects invalid `type` and non-positive amounts.
- `test/features/transactions/add_transaction_screen_test.dart`: Added 6 widget tests covering inline validation, error clearing, transaction creation, missing transaction state, and editing with month summary invalidation.

## Local Validation
- `dart format .`: Passed
- `flutter analyze`: Passed (`No issues found! (ran in 5.6s)`)
- `flutter test`: Passed (`00:18 +148: All tests passed!`)
- `flutter build apk --debug`: Passed (`Running Gradle task 'assembleDebug'... 85.3s`, `✓ Built build/app/outputs/flutter-apk/app-debug.apk`)
- `git diff --check`: Passed (clean)
