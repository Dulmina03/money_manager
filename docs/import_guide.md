# Transaction Import Guide

## Overview

The Money Manager import feature lets you bring transaction data from an external CSV spreadsheet or a JSON backup file into the app. All imported transactions are stored in LKR and cannot overwrite existing budgets, reminders, or categories.

## Getting started

1. Open the app and tap **More → Settings**.
2. Under **Data & Backup**, tap **Import Transactions**.
3. Tap **Choose CSV or JSON file** and select your file.
4. Tap **Import File**.
5. Review the import summary (imported count, duplicates skipped, any row errors).

---

## Supported file formats

### Excel (.xlsx)

The importer natively accepts exports from Money Manager applications:
- Looks for the sheet named **Money Manager** (or the primary worksheet).
- Handles multiple columns named **Account** by position and semantic mapping: the first column represents the source account (e.g. `Cash`), while the second numeric column is ignored.
- Verifies consistency between `LKR` and `Amount` columns.
- Preserves full timestamps (date and time) and category emojis (e.g. `🍜 Food`, `🚖 Transport`, `👬🏻 Social Life`).
- Automatically provisions new categories if they do not already exist in the database.
- Idempotency combines file fingerprint and row indices, ensuring genuine duplicate rows within the source file are kept while re-importing the same file skips all duplicates.

### CSV

The importer accepts RFC 4180-compliant CSV files.

**Required columns** (case-insensitive, any order):

| Column | Description |
|--------|-------------|
| `Date` | Transaction date in `yyyy-MM-dd` format |
| `Type` | `expense` or `income` (also accepts `debit`/`credit`) |
| `Amount` | Positive decimal, e.g. `1500.00` |

**Optional columns:**

| Column | Description |
|--------|-------------|
| `Time` | Time in `HH:mm:ss` or `HH:mm` format |
| `Currency` | Must be `LKR` or blank (blank = assumed LKR) |
| `Category` | Category name (case-insensitive match; falls back to *Other* if not found) |
| `Title` | Short description — stored as `—` if blank |
| `Note` | Freeform note; may span multiple lines if the field is quoted |
| `Transaction ID` | Ignored during import |
| `Source` | Ignored during import |

**Sample CSV** (`sample_import_template.csv` in the project root):

```csv
Date,Time,Type,Amount,Currency,Category,Title,Note
2025-01-15,08:30:00,expense,1500.00,LKR,Food & Dining,Breakfast,Morning coffee
2025-01-16,,income,150000.00,LKR,Salary,January salary,
```

### JSON

Two JSON shapes are accepted:

**1. Bare list of transaction objects:**
```json
[
  {
    "occurredAt": "2025-01-15T08:30:00Z",
    "type": "expense",
    "amount": "1500.00",
    "category": "Food & Dining",
    "title": "Breakfast"
  }
]
```

**2. Full app backup envelope** (produced by *Create Local Backup*):
```json
{
  "version": 1,
  "currency": "LKR",
  "exportedAt": "2025-01-15T00:00:00Z",
  "transactions": [ ... ],
  "categories": [ ... ],
  "budgets": [ ... ],
  "reminders": [ ... ]
}
```

> [!NOTE]
> When importing a JSON backup envelope, only the **transactions** array is imported. Categories, budgets, reminders and settings in the envelope are **not** affected.

**JSON transaction fields:**

| Field | Required | Description |
|-------|----------|-------------|
| `occurredAt` | Yes | ISO 8601 datetime |
| `type` | Yes | `expense` or `income` |
| `amountMinor` | Yes* | Integer minor units (e.g. `150000` = Rs. 1500.00) |
| `amount` | Yes* | Decimal string — used if `amountMinor` absent |
| `categoryId` | No | Category DB ID; falls back to *Other* if not found |
| `category` | No | Category name string; used if `categoryId` absent |
| `title` | No | Description; stored as `—` if blank |
| `note` | No | Freeform note |
| `idempotencyKey` | No | Used for duplicate detection; auto-generated if absent |

*Either `amountMinor` or `amount` must be present.*

---

## Currency enforcement

> [!IMPORTANT]
> Only **Sri Lankan Rupees (LKR)** are accepted. If the file's `currency` column (or the JSON envelope's `"currency"` key) contains any other currency code (e.g. `USD`, `EUR`), the entire import is rejected with an error message. No partial import occurs.

Blank currency fields are treated as LKR.

---

## Duplicate detection

Each imported row is assigned an **idempotency key** derived from its date, time, type, amount, category and title. If a transaction with the same key already exists in the database, the row is counted as a duplicate and skipped — it is never imported twice.

For JSON rows that include an `idempotencyKey` field (e.g. from a previous export), that key is used directly.

---

## Error handling

- **Structural errors** (missing required column, empty file, malformed JSON): the entire import is rejected before any data is written.
- **Row errors** (invalid date, non-positive amount, unsupported type): the offending rows are skipped and listed in the summary. Valid rows are still imported.
- **Foreign currency**: the entire import is rejected — no partial writes.

---

## What is NOT affected by import

Importing transactions **never** modifies:

- Categories
- Budgets
- Reminders
- App settings
- Existing transactions (duplicates are skipped, not overwritten)

---

## Troubleshooting

| Problem | Solution |
|---------|----------|
| "Missing required column" | Ensure your CSV has at least `Date`, `Type`, `Amount` headers |
| "Invalid date format" | Use `yyyy-MM-dd` (e.g. `2025-01-15`) |
| "Foreign currency rejected" | Remove or change the Currency column value to `LKR` |
| "No expense/income categories exist" | Create at least one category of each type in Settings → Categories |
| All rows skipped as duplicates | File was already imported; check for a newer export |

