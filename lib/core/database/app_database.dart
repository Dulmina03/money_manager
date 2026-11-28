import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [Categories, Transactions, Budgets, Reminders, AppSettings],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  /// In-memory database for unit tests.
  AppDatabase.memory() : super(NativeDatabase.memory());

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) async {
      await m.createAll();
      await _seedDefaultCategories();
      await into(
        appSettings,
      ).insert(AppSettingsCompanion.insert(key: 'currency_code', value: 'LKR'));
    },
    onUpgrade: (Migrator m, int from, int to) async {
      if (from < 2) {
        // Create indexes on Transactions table added in schema v2.
        await m.createIndex(transactionsOccurredAtIdx);
        await m.createIndex(transactionsTypeOccurredAtIdx);
        await m.createIndex(transactionsCategoryIdIdx);
      }
    },
    beforeOpen: (details) async {
      // Repair any transaction rows that have ISO-text date columns written by
      // the native Kotlin NotificationExpenseStore before the fix. Drift
      // stores DateTimes as Unix-seconds integers (storeDateTimeAsText=false),
      // so text values would cause FormatException on read.
      // Avoid table scans and write locks on newly created or clean databases.
      if (!details.wasCreated) {
        final legacyRows = await customSelect(
          "SELECT 1 FROM transactions WHERE typeof(occurred_at) = 'text' LIMIT 1",
        ).get();
        if (legacyRows.isNotEmpty) {
          await customStatement('''
            UPDATE transactions
            SET occurred_at = CAST(strftime('%s', occurred_at) AS INTEGER),
                created_at  = CAST(strftime('%s', created_at)  AS INTEGER),
                updated_at  = CAST(strftime('%s', updated_at)  AS INTEGER)
            WHERE typeof(occurred_at) = 'text'
          ''');
        }
      }
    },
  );

  Future<void> _seedDefaultCategories() async {
    final now = DateTime.now().toUtc();
    const expenseDefaults = [
      ('Food & Dining', 'restaurant', 0xFF7845EC),
      ('Transport', 'directions_car', 0xFF40DFB4),
      ('Shopping', 'shopping_bag', 0xFFE879A0),
      ('Bills', 'receipt_long', 0xFFF59E0B),
      ('Groceries', 'local_grocery_store', 0xFF7845EC),
      ('Health', 'favorite', 0xFFEF4444),
      ('Education', 'school', 0xFF74738A),
      ('Other', 'more_horiz', 0xFF74738A),
    ];
    const incomeDefaults = [
      ('Salary', 'payments', 0xFF40DFB4),
      ('Freelance', 'work', 0xFF7845EC),
      ('Gift', 'card_giftcard', 0xFFE879A0),
      ('Other Income', 'more_horiz', 0xFF74738A),
    ];

    var order = 0;
    for (final item in expenseDefaults) {
      await into(categories).insert(
        CategoriesCompanion.insert(
          name: item.$1,
          kind: 'expense',
          iconName: item.$2,
          colorValue: item.$3,
          sortOrder: Value(order++),
          isDefault: const Value(true),
          createdAt: now,
          updatedAt: now,
        ),
      );
    }
    order = 0;
    for (final item in incomeDefaults) {
      await into(categories).insert(
        CategoriesCompanion.insert(
          name: item.$1,
          kind: 'income',
          iconName: item.$2,
          colorValue: item.$3,
          sortOrder: Value(order++),
          isDefault: const Value(true),
          createdAt: now,
          updatedAt: now,
        ),
      );
    }
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, 'money_manager.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
