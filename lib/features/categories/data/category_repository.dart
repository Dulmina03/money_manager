import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';

class CategoryRepository {
  CategoryRepository(this._db);

  final AppDatabase _db;

  Stream<List<Category>> watchByKind(
    String kind, {
    bool includeArchived = false,
  }) {
    final query = _db.select(_db.categories)
      ..where((t) => t.kind.equals(kind))
      ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]);
    if (!includeArchived) {
      query.where((t) => t.isArchived.equals(false));
    }
    return query.watch();
  }

  Stream<List<Category>> watchAll({bool includeArchived = false}) {
    final query = _db.select(_db.categories)
      ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]);
    if (!includeArchived) {
      query.where((t) => t.isArchived.equals(false));
    }
    return query.watch();
  }

  Future<List<Category>> getByKind(
    String kind, {
    bool includeArchived = false,
  }) {
    final query = _db.select(_db.categories)
      ..where((t) => t.kind.equals(kind))
      ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]);
    if (!includeArchived) {
      query.where((t) => t.isArchived.equals(false));
    }
    return query.get();
  }

  Future<Category?> getById(int id) {
    return (_db.select(
      _db.categories,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<int> create({
    required String name,
    required String kind,
    required String iconName,
    required int colorValue,
  }) async {
    final now = DateTime.now().toUtc();
    final maxOrder = await _maxSortOrder(kind);
    return _db
        .into(_db.categories)
        .insert(
          CategoriesCompanion.insert(
            name: name.trim(),
            kind: kind,
            iconName: iconName,
            colorValue: colorValue,
            sortOrder: Value(maxOrder + 1),
            createdAt: now,
            updatedAt: now,
          ),
        );
  }

  Future<void> rename(int id, String name) async {
    await (_db.update(_db.categories)..where((t) => t.id.equals(id))).write(
      CategoriesCompanion(
        name: Value(name.trim()),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
  }

  Future<void> updateAppearance({
    required int id,
    required String iconName,
    required int colorValue,
  }) async {
    await (_db.update(_db.categories)..where((t) => t.id.equals(id))).write(
      CategoriesCompanion(
        iconName: Value(iconName),
        colorValue: Value(colorValue),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
  }

  Future<void> archive(int id) async {
    await (_db.update(_db.categories)..where((t) => t.id.equals(id))).write(
      CategoriesCompanion(
        isArchived: const Value(true),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
  }

  Future<void> restore(int id) async {
    await (_db.update(_db.categories)..where((t) => t.id.equals(id))).write(
      CategoriesCompanion(
        isArchived: const Value(false),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
  }

  Future<void> reorder(String kind, List<int> orderedIds) async {
    await _db.transaction(() async {
      for (var i = 0; i < orderedIds.length; i++) {
        await (_db.update(_db.categories)
              ..where((t) => t.id.equals(orderedIds[i]) & t.kind.equals(kind)))
            .write(
              CategoriesCompanion(
                sortOrder: Value(i),
                updatedAt: Value(DateTime.now().toUtc()),
              ),
            );
      }
    });
  }

  Future<int> _maxSortOrder(String kind) async {
    final rows = await (_db.select(
      _db.categories,
    )..where((t) => t.kind.equals(kind))).get();
    if (rows.isEmpty) return -1;
    return rows.map((e) => e.sortOrder).reduce((a, b) => a > b ? a : b);
  }
}
