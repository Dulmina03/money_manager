import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/utilities/money.dart';

class TransactionRepository {
  TransactionRepository(this._db);

  final AppDatabase _db;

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
      query.where((t) => t.title.like('%${titleQuery.trim()}%'));
    }

    return query.watch();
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

  Future<Money> sumForMonth({
    required int year,
    required int month,
    required String type,
  }) async {
    final start = DateTime.utc(year, month, 1);
    final end = DateTime.utc(year, month + 1, 1);
    final rows =
        await (_db.select(_db.transactions)..where(
              (t) =>
                  t.type.equals(type) &
                  t.occurredAt.isBiggerOrEqualValue(start) &
                  t.occurredAt.isSmallerThanValue(end),
            ))
            .get();
    final total = rows.fold<int>(0, (sum, row) => sum + row.amountMinor);
    return Money.fromMinorUnits(total);
  }
}
