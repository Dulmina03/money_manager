import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/utilities/money.dart';
import '../../reminders/data/android_reminder_scheduler.dart';

class TransactionRepository {
  TransactionRepository(this._db);

  final AppDatabase _db;

  Expression<bool> _titleContains($TransactionsTable t, String query) {
    final needle = query.trim().toLowerCase();
    return FunctionCallExpression<int>('INSTR', [
      t.title.lower(),
      Variable.withString(needle),
    ]).isBiggerThanValue(0);
  }

  Stream<List<Transaction>> watchRecent({int limit = 10}) {
    return (_db.select(_db.transactions)
          ..orderBy([
            (t) => OrderingTerm.desc(t.occurredAt),
            (t) => OrderingTerm.desc(t.id),
          ])
          ..limit(limit))
        .watch();
  }

  Stream<List<Transaction>> watchFiltered({
    String? type,
    int? categoryId,
    DateTime? from,
    DateTime? to,
    String? titleQuery,
  }) {
    final query = _db.select(_db.transactions)
      ..orderBy([
        (t) => OrderingTerm.desc(t.occurredAt),
        (t) => OrderingTerm.desc(t.id),
      ]);

    if (type != null) {
      query.where((t) => t.type.equals(type));
    }
    if (categoryId != null) {
      query.where((t) => t.categoryId.equals(categoryId));
    }
    if (from != null) {
      query.where((t) => t.occurredAt.isBiggerOrEqualValue(from));
    }
    if (to != null) {
      query.where((t) => t.occurredAt.isSmallerThanValue(to));
    }
    if (titleQuery != null && titleQuery.trim().isNotEmpty) {
      query.where((t) => _titleContains(t, titleQuery));
    }

    return query.watch();
  }

  /// Watches transactions for a specific local calendar month.
  /// Converts the month boundary into UTC [from, to) boundaries matching SQLite occurredAt values.
  Stream<List<Transaction>> watchForMonth({
    required int year,
    required int month,
    String? type,
    int? categoryId,
    String? titleQuery,
  }) {
    final startLocal = DateTime(year, month, 1);
    final endLocal = DateTime(year, month + 1, 1);
    final fromUtc = startLocal.toUtc();
    final toUtc = endLocal.toUtc();

    return watchFiltered(
      type: type,
      categoryId: categoryId,
      from: fromUtc,
      to: toUtc,
      titleQuery: titleQuery,
    );
  }

  /// Retrieves transactions for a specific local calendar month as a one-shot Future.
  Future<List<Transaction>> getForMonth({
    required int year,
    required int month,
    String? type,
    int? categoryId,
    String? titleQuery,
  }) {
    final startLocal = DateTime(year, month, 1);
    final endLocal = DateTime(year, month + 1, 1);
    final fromUtc = startLocal.toUtc();
    final toUtc = endLocal.toUtc();

    final query = _db.select(_db.transactions)
      ..orderBy([
        (t) => OrderingTerm.desc(t.occurredAt),
        (t) => OrderingTerm.desc(t.id),
      ])
      ..where(
        (t) =>
            t.occurredAt.isBiggerOrEqualValue(fromUtc) &
            t.occurredAt.isSmallerThanValue(toUtc),
      );

    if (type != null) {
      query.where((t) => t.type.equals(type));
    }
    if (categoryId != null) {
      query.where((t) => t.categoryId.equals(categoryId));
    }
    if (titleQuery != null && titleQuery.trim().isNotEmpty) {
      query.where((t) => _titleContains(t, titleQuery));
    }

    return query.get();
  }

  Future<Transaction?> getById(int id) {
    return (_db.select(
      _db.transactions,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<int> create({
    required Money amount,
    required String type,
    required int categoryId,
    required String title,
    String? note,
    required DateTime occurredAt,
    String source = 'manual',
    String? idempotencyKey,
  }) async {
    if (amount.minorUnits <= 0) {
      throw ArgumentError('Amount must be positive');
    }
    if (type != 'expense' && type != 'income') {
      throw ArgumentError('Invalid transaction type');
    }

    if (idempotencyKey != null) {
      final existing =
          await (_db.select(_db.transactions)
                ..where((t) => t.idempotencyKey.equals(idempotencyKey)))
              .getSingleOrNull();
      if (existing != null) return existing.id;
    }

    final now = DateTime.now().toUtc();
    return _db
        .into(_db.transactions)
        .insert(
          TransactionsCompanion.insert(
            amountMinor: amount.minorUnits,
            type: type,
            categoryId: categoryId,
            title: title.trim(),
            note: Value(note?.trim().isEmpty == true ? null : note?.trim()),
            occurredAt: occurredAt.toUtc(),
            createdAt: now,
            updatedAt: now,
            source: Value(source),
            idempotencyKey: Value(idempotencyKey),
          ),
        );
  }

  Future<void> update({
    required int id,
    required Money amount,
    required String type,
    required int categoryId,
    required String title,
    String? note,
    required DateTime occurredAt,
  }) async {
    if (amount.minorUnits <= 0) {
      throw ArgumentError('Amount must be positive');
    }
    if (type != 'expense' && type != 'income') {
      throw ArgumentError('Invalid transaction type');
    }

    await (_db.update(_db.transactions)..where((t) => t.id.equals(id))).write(
      TransactionsCompanion(
        amountMinor: Value(amount.minorUnits),
        type: Value(type),
        categoryId: Value(categoryId),
        title: Value(title.trim()),
        note: Value(note?.trim().isEmpty == true ? null : note?.trim()),
        occurredAt: Value(occurredAt.toUtc()),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
  }

  Future<void> delete(int id) async {
    await (_db.delete(_db.transactions)..where((t) => t.id.equals(id))).go();
  }

  /// Calculates monthly income and expense totals in a single grouped SQLite query.
  /// Converts the local calendar month boundary into UTC [from, to) boundaries.
  Future<({Money income, Money expense})> sumForMonthCombined({
    required int year,
    required int month,
  }) async {
    final startLocal = DateTime(year, month, 1);
    final endLocal = DateTime(year, month + 1, 1);
    final fromUtc = startLocal.toUtc();
    final toUtc = endLocal.toUtc();

    final totalCol = _db.transactions.amountMinor.sum();
    final typeCol = _db.transactions.type;

    final query = _db.selectOnly(_db.transactions)
      ..addColumns([typeCol, totalCol])
      ..where(
        _db.transactions.occurredAt.isBiggerOrEqualValue(fromUtc) &
            _db.transactions.occurredAt.isSmallerThanValue(toUtc),
      )
      ..groupBy([typeCol]);

    final rows = await query.get();
    var incomeMinor = 0;
    var expenseMinor = 0;

    for (final row in rows) {
      final type = row.read(typeCol);
      final total = row.read(totalCol) ?? 0;
      if (type == 'income') {
        incomeMinor = total;
      } else if (type == 'expense') {
        expenseMinor = total;
      }
    }

    return (
      income: Money.fromMinorUnits(incomeMinor),
      expense: Money.fromMinorUnits(expenseMinor),
    );
  }

  Future<Money> sumForMonth({
    required int year,
    required int month,
    required String type,
  }) async {
    final startLocal = DateTime(year, month, 1);
    final endLocal = DateTime(year, month + 1, 1);
    final fromUtc = startLocal.toUtc();
    final toUtc = endLocal.toUtc();
    final totalCol = _db.transactions.amountMinor.sum();
    final query = _db.selectOnly(_db.transactions)
      ..addColumns([totalCol])
      ..where(
        _db.transactions.type.equals(type) &
            _db.transactions.occurredAt.isBiggerOrEqualValue(fromUtc) &
            _db.transactions.occurredAt.isSmallerThanValue(toUtc),
      );
    final row = await query.getSingle();
    final total = row.read(totalCol) ?? 0;
    return Money.fromMinorUnits(total);
  }

  /// Reconciles expenses entered directly via Android notification replies into Drift.
  Future<int> syncPendingNotificationExpenses(
    AndroidReminderScheduler scheduler,
  ) async {
    final pending = await scheduler.getPendingNotificationExpenses();
    var synced = 0;
    for (final item in pending) {
      if (item.amountMinor <= 0 || item.idempotencyKey.isEmpty) {
        continue;
      }
      try {
        await create(
          amount: Money.fromMinorUnits(item.amountMinor),
          type: 'expense',
          categoryId: item.categoryId,
          title: item.title,
          occurredAt: DateTime.fromMillisecondsSinceEpoch(
            item.occurredAtMillis,
            isUtc: true,
          ),
          source: item.source,
          idempotencyKey: item.idempotencyKey,
        );
        await scheduler.markNotificationExpenseSynced(item.idempotencyKey);
        synced++;
      } catch (e, stack) {
        // Log sync errors with stack trace to aid debugging without swallowing silently
        // ignore: avoid_print
        print(
          'Error syncing pending notification expense (${item.idempotencyKey}): $e\n$stack',
        );
      }
    }
    return synced;
  }
}
