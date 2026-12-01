import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import 'category_repository.dart';

final categoryRepositoryProvider = Provider<CategoryRepository>((ref) {
  return CategoryRepository(ref.watch(appDatabaseProvider));
});

final expenseCategoriesProvider = StreamProvider<List<Category>>((ref) {
  return ref.watch(categoryRepositoryProvider).watchByKind('expense');
});

final incomeCategoriesProvider = StreamProvider<List<Category>>((ref) {
  return ref.watch(categoryRepositoryProvider).watchByKind('income');
});

final categoriesByKindWithArchivedProvider =
    StreamProvider.family<List<Category>, String>((ref, kind) {
      return ref
          .watch(categoryRepositoryProvider)
          .watchByKind(kind, includeArchived: true);
    });

final allCategoriesProvider = StreamProvider<List<Category>>((ref) {
  return ref.watch(categoryRepositoryProvider).watchAll();
});

final allCategoriesWithArchivedProvider = StreamProvider<List<Category>>((ref) {
  return ref.watch(categoryRepositoryProvider).watchAll(includeArchived: true);
});

final categoriesByIdProvider = Provider<Map<int, Category>>((ref) {
  final cats = ref.watch(allCategoriesWithArchivedProvider).value ?? const [];
  return {for (final c in cats) c.id: c};
});
