import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';

/// Strategy to use when restoring a backup.
enum RestoreMode {
  /// Clears existing data (or non-defaults) and replaces with backup data.
  replace,

  /// Adds new records without overwriting existing matching records.
  merge,
}

/// Result summary of a backup restore operation.
class RestoreResult {
  const RestoreResult({
    required this.categoriesRestored,
    required this.transactionsRestored,
    required this.budgetsRestored,
    required this.remindersRestored,
    required this.settingsRestored,
  });

  final int categoriesRestored;
  final int transactionsRestored;
  final int budgetsRestored;
  final int remindersRestored;
  final int settingsRestored;
}

/// Exception thrown when a backup JSON is invalid or incompatible.
class BackupValidationException implements Exception {
  const BackupValidationException(this.message);
  final String message;

  @override
  String toString() => 'BackupValidationException: $message';
}

/// Service responsible for JSON backup serialization and atomic, validated restoration.
class JsonBackupService {
  const JsonBackupService(this._db);

  final AppDatabase _db;

  static const int currentBackupVersion = 1;

  /// Creates a full JSON backup of application data.
  Future<String> createBackupJson() async {
    final categories = await _db.select(_db.categories).get();
    final transactions = await _db.select(_db.transactions).get();
    final budgets = await _db.select(_db.budgets).get();
    final reminders = await _db.select(_db.reminders).get();
    final settings = await _db.select(_db.appSettings).get();

    final data = <String, dynamic>{
      'version': currentBackupVersion,
      'currency': AppConstants.defaultCurrencyCode,
      'appName': AppConstants.appName,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'categories': categories
          .map(
            (c) => {
              'id': c.id,
              'name': c.name,
              'kind': c.kind,
              'iconName': c.iconName,
              'colorValue': c.colorValue,
              'sortOrder': c.sortOrder,
              'isArchived': c.isArchived,
              'isDefault': c.isDefault,
              'createdAt': c.createdAt.toUtc().toIso8601String(),
              'updatedAt': c.updatedAt.toUtc().toIso8601String(),
            },
          )
          .toList(),
      'transactions': transactions
          .map(
            (t) => {
              'id': t.id,
              'amountMinor': t.amountMinor,
              'type': t.type,
              'categoryId': t.categoryId,
              'title': t.title,
              'note': t.note,
              'occurredAt': t.occurredAt.toUtc().toIso8601String(),
              'createdAt': t.createdAt.toUtc().toIso8601String(),
              'updatedAt': t.updatedAt.toUtc().toIso8601String(),
              'source': t.source,
              'idempotencyKey': t.idempotencyKey,
            },
          )
          .toList(),
      'budgets': budgets
          .map(
            (b) => {
              'id': b.id,
              'year': b.year,
              'month': b.month,
              'categoryId': b.categoryId,
              'limitMinor': b.limitMinor,
              'createdAt': b.createdAt.toUtc().toIso8601String(),
              'updatedAt': b.updatedAt.toUtc().toIso8601String(),
            },
          )
          .toList(),
      'reminders': reminders
          .map(
            (r) => {
              'id': r.id,
              'title': r.title,
              'message': r.message,
              'categoryId': r.categoryId,
              'hour': r.hour,
              'minute': r.minute,
              'recurrenceType': r.recurrenceType,
              'recurrenceJson': r.recurrenceJson,
              'isEnabled': r.isEnabled,
              'snoozeMinutes': r.snoozeMinutes,
              'oneTimeAt': r.oneTimeAt?.toUtc().toIso8601String(),
              'nextScheduledAt': r.nextScheduledAt?.toUtc().toIso8601String(),
              'lastTriggeredAt': r.lastTriggeredAt?.toUtc().toIso8601String(),
              'createdAt': r.createdAt.toUtc().toIso8601String(),
              'updatedAt': r.updatedAt.toUtc().toIso8601String(),
            },
          )
          .toList(),
      'settings': settings
          .map((s) => {'key': s.key, 'value': s.value})
          .toList(),
    };

    return const JsonEncoder.withIndent('  ').convert(data);
  }

  /// Parses and validates a JSON backup string without modifying the database.
  Map<String, dynamic> validateBackupJson(String jsonString) {
    dynamic parsed;
    try {
      parsed = jsonDecode(jsonString);
    } catch (e) {
      throw const BackupValidationException('Invalid JSON format.');
    }

    if (parsed is! Map<String, dynamic>) {
      throw const BackupValidationException(
        'Backup payload must be a JSON object.',
      );
    }

    final version = parsed['version'];
    if (version == null || version is! int) {
      throw const BackupValidationException(
        'Missing or invalid backup version.',
      );
    }

    if (version < 1 || version > currentBackupVersion) {
      throw BackupValidationException(
        'Unsupported backup version $version. Supported version is $currentBackupVersion.',
      );
    }

    final currency = parsed['currency'];
    if (currency != null && currency != AppConstants.defaultCurrencyCode) {
      throw BackupValidationException(
        'Incompatible currency: $currency. This app requires ${AppConstants.defaultCurrencyCode}.',
      );
    }

    if (parsed['categories'] is! List) {
      throw const BackupValidationException(
        'Invalid or missing categories array.',
      );
    }
    if (parsed['transactions'] is! List) {
      throw const BackupValidationException(
        'Invalid or missing transactions array.',
      );
    }
    if (parsed['budgets'] is! List) {
      throw const BackupValidationException(
        'Invalid or missing budgets array.',
      );
    }
    if (parsed['reminders'] is! List) {
      throw const BackupValidationException(
        'Invalid or missing reminders array.',
      );
    }
    if (parsed['settings'] != null && parsed['settings'] is! List) {
      throw const BackupValidationException('Invalid settings array.');
    }

    _validateRecords(parsed);

    return parsed;
  }

  void _validateRecords(Map<String, dynamic> data) {
    final categories = data['categories'] as List;
    for (var i = 0; i < categories.length; i++) {
      final item = categories[i];
      if (item is! Map<String, dynamic>) {
        throw BackupValidationException(
          'Category at index $i is not an object.',
        );
      }
      if (item['id'] is! int ||
          item['name'] is! String ||
          (item['name'] as String).trim().isEmpty) {
        throw BackupValidationException(
          'Category at index $i has invalid id or name.',
        );
      }
      final kind = item['kind'];
      if (kind != 'expense' && kind != 'income') {
        throw BackupValidationException(
          'Category at index $i has invalid kind "$kind".',
        );
      }
      _requireIsoDate(item['createdAt'], 'Category', i, 'createdAt');
      _requireIsoDate(item['updatedAt'], 'Category', i, 'updatedAt');
    }

    final transactions = data['transactions'] as List;
    for (var i = 0; i < transactions.length; i++) {
      final item = transactions[i];
      if (item is! Map<String, dynamic>) {
        throw BackupValidationException(
          'Transaction at index $i is not an object.',
        );
      }
      final amount = item['amountMinor'];
      if (amount is! int || amount <= 0) {
        throw BackupValidationException(
          'Transaction at index $i has non-positive or invalid amountMinor.',
        );
      }
      final type = item['type'];
      if (type != 'expense' && type != 'income') {
        throw BackupValidationException(
          'Transaction at index $i has invalid type "$type".',
        );
      }
      if (item['categoryId'] is! int || item['title'] is! String) {
        throw BackupValidationException(
          'Transaction at index $i has invalid categoryId or title.',
        );
      }
      _requireIsoDate(item['occurredAt'], 'Transaction', i, 'occurredAt');
      _requireIsoDate(item['createdAt'], 'Transaction', i, 'createdAt');
      _requireIsoDate(item['updatedAt'], 'Transaction', i, 'updatedAt');
    }

    final budgets = data['budgets'] as List;
    for (var i = 0; i < budgets.length; i++) {
      final item = budgets[i];
      if (item is! Map<String, dynamic>) {
        throw BackupValidationException('Budget at index $i is not an object.');
      }
      final month = item['month'];
      final limit = item['limitMinor'];
      if (item['year'] is! int ||
          month is! int ||
          month < 1 ||
          month > 12 ||
          limit is! int ||
          limit <= 0) {
        throw BackupValidationException(
          'Budget at index $i has invalid year, month, or limitMinor.',
        );
      }
      _requireIsoDate(item['createdAt'], 'Budget', i, 'createdAt');
      _requireIsoDate(item['updatedAt'], 'Budget', i, 'updatedAt');
    }

    final reminders = data['reminders'] as List;
    for (var i = 0; i < reminders.length; i++) {
      final item = reminders[i];
      if (item is! Map<String, dynamic>) {
        throw BackupValidationException(
          'Reminder at index $i is not an object.',
        );
      }
      final hour = item['hour'];
      final minute = item['minute'];
      if (item['title'] is! String ||
          item['message'] is! String ||
          item['categoryId'] is! int ||
          hour is! int ||
          hour < 0 ||
          hour > 23 ||
          minute is! int ||
          minute < 0 ||
          minute > 59) {
        throw BackupValidationException(
          'Reminder at index $i has invalid fields or schedule time.',
        );
      }
      _requireIsoDate(item['createdAt'], 'Reminder', i, 'createdAt');
      _requireIsoDate(item['updatedAt'], 'Reminder', i, 'updatedAt');
    }

    final settings = data['settings'] as List?;
    if (settings != null) {
      for (var i = 0; i < settings.length; i++) {
        final item = settings[i];
        if (item is! Map<String, dynamic> ||
            item['key'] is! String ||
            item['value'] is! String) {
          throw BackupValidationException(
            'Setting at index $i must contain string key and value.',
          );
        }
      }
    }
  }

  void _requireIsoDate(Object? value, String entity, int index, String field) {
    if (value is! String || DateTime.tryParse(value) == null) {
      throw BackupValidationException(
        '$entity at index $index has invalid $field timestamp.',
      );
    }
  }

  /// Restores data from validated backup JSON.
  ///
  /// Uses a single database transaction so that if any record is corrupt or fails,
  /// the entire operation is rolled back and existing user data is protected.
  Future<RestoreResult> restoreBackup(
    String jsonString, {
    RestoreMode mode = RestoreMode.replace,
  }) async {
    final data = validateBackupJson(jsonString);

    final rawCategories = (data['categories'] as List)
        .cast<Map<String, dynamic>>();
    final rawTransactions = (data['transactions'] as List)
        .cast<Map<String, dynamic>>();
    final rawBudgets = (data['budgets'] as List).cast<Map<String, dynamic>>();
    final rawReminders = (data['reminders'] as List)
        .cast<Map<String, dynamic>>();
    final rawSettings =
        (data['settings'] as List?)?.cast<Map<String, dynamic>>() ?? [];

    return _db.transaction<RestoreResult>(() async {
      final categoryIdMap = <int, int>{};

      if (mode == RestoreMode.replace) {
        // In replace mode, delete all dependent tables first, then categories.
        await _db.delete(_db.budgets).go();
        await _db.delete(_db.reminders).go();
        await _db.delete(_db.transactions).go();
        await _db.delete(_db.categories).go();
      }

      // Existing categories for merge deduplication
      final existingCategories = await _db.select(_db.categories).get();
      final categoryByKey = <String, Category>{};
      for (final cat in existingCategories) {
        categoryByKey['${cat.name.trim().toLowerCase()}_${cat.kind}'] = cat;
      }

      int categoriesRestored = 0;
      for (final raw in rawCategories) {
        final origId = raw['id'] as int;
        final name = (raw['name'] as String).trim();
        final kind = raw['kind'] as String;
        final key = '${name.toLowerCase()}_$kind';

        if (mode == RestoreMode.merge && categoryByKey.containsKey(key)) {
          categoryIdMap[origId] = categoryByKey[key]!.id;
          continue;
        }

        final companion = CategoriesCompanion.insert(
          name: name,
          kind: kind,
          iconName: raw['iconName'] as String? ?? 'more_horiz',
          colorValue: raw['colorValue'] as int? ?? 0xFF7845EC,
          sortOrder: Value(raw['sortOrder'] as int? ?? 0),
          isArchived: Value(raw['isArchived'] as bool? ?? false),
          isDefault: Value(raw['isDefault'] as bool? ?? false),
          createdAt: DateTime.parse(raw['createdAt'] as String).toUtc(),
          updatedAt: DateTime.parse(raw['updatedAt'] as String).toUtc(),
        );

        final newId = await _db.into(_db.categories).insert(companion);
        categoryIdMap[origId] = newId;
        categoriesRestored++;
      }

      // Restore Transactions
      int transactionsRestored = 0;
      final existingTx = await _db.select(_db.transactions).get();
      final existingKeys = existingTx
          .map((t) => t.idempotencyKey)
          .whereType<String>()
          .toSet();

      for (final raw in rawTransactions) {
        final origCatId = raw['categoryId'] as int;
        final mappedCatId = categoryIdMap[origCatId];
        if (mappedCatId == null) {
          // If category is somehow missing, fall back to first category
          continue;
        }

        final idempotencyKey = raw['idempotencyKey'] as String?;
        if (idempotencyKey != null && existingKeys.contains(idempotencyKey)) {
          // Skip duplicate in merge mode
          continue;
        }

        final companion = TransactionsCompanion.insert(
          amountMinor: raw['amountMinor'] as int,
          type: raw['type'] as String,
          categoryId: mappedCatId,
          title: raw['title'] as String,
          note: Value(raw['note'] as String?),
          occurredAt: DateTime.parse(raw['occurredAt'] as String).toUtc(),
          createdAt: DateTime.parse(raw['createdAt'] as String).toUtc(),
          updatedAt: DateTime.parse(raw['updatedAt'] as String).toUtc(),
          source: Value(raw['source'] as String? ?? 'manual'),
          idempotencyKey: Value(idempotencyKey),
        );

        await _db.into(_db.transactions).insert(companion);
        if (idempotencyKey != null) existingKeys.add(idempotencyKey);
        transactionsRestored++;
      }

      // Restore Budgets
      int budgetsRestored = 0;
      for (final raw in rawBudgets) {
        final year = raw['year'] as int;
        final month = raw['month'] as int;
        final origCatId = raw['categoryId'] as int?;
        final mappedCatId = origCatId != null ? categoryIdMap[origCatId] : null;

        if (origCatId != null && mappedCatId == null) {
          continue;
        }

        final companion = BudgetsCompanion.insert(
          year: year,
          month: month,
          categoryId: Value(mappedCatId),
          limitMinor: raw['limitMinor'] as int,
          createdAt: DateTime.parse(raw['createdAt'] as String).toUtc(),
          updatedAt: DateTime.parse(raw['updatedAt'] as String).toUtc(),
        );

        if (mode == RestoreMode.replace) {
          await _db.into(_db.budgets).insert(companion);
          budgetsRestored++;
        } else {
          // Merge: check if exists
          final existing =
              await (_db.select(_db.budgets)
                    ..where((b) => b.year.equals(year) & b.month.equals(month))
                    ..where(
                      (b) => mappedCatId == null
                          ? b.categoryId.isNull()
                          : b.categoryId.equals(mappedCatId),
                    ))
                  .getSingleOrNull();

          if (existing == null) {
            await _db.into(_db.budgets).insert(companion);
            budgetsRestored++;
          }
        }
      }

      // Restore Reminders
      int remindersRestored = 0;
      for (final raw in rawReminders) {
        final origCatId = raw['categoryId'] as int;
        final mappedCatId = categoryIdMap[origCatId];
        if (mappedCatId == null) {
          continue;
        }

        final companion = RemindersCompanion.insert(
          title: raw['title'] as String,
          message: raw['message'] as String,
          categoryId: mappedCatId,
          hour: raw['hour'] as int,
          minute: raw['minute'] as int,
          recurrenceType: raw['recurrenceType'] as String,
          recurrenceJson: Value(raw['recurrenceJson'] as String? ?? '{}'),
          isEnabled: Value(raw['isEnabled'] as bool? ?? true),
          snoozeMinutes: Value(raw['snoozeMinutes'] as int?),
          oneTimeAt: Value(
            raw['oneTimeAt'] != null
                ? DateTime.parse(raw['oneTimeAt'] as String).toUtc()
                : null,
          ),
          nextScheduledAt: Value(
            raw['nextScheduledAt'] != null
                ? DateTime.parse(raw['nextScheduledAt'] as String).toUtc()
                : null,
          ),
          lastTriggeredAt: Value(
            raw['lastTriggeredAt'] != null
                ? DateTime.parse(raw['lastTriggeredAt'] as String).toUtc()
                : null,
          ),
          createdAt: DateTime.parse(raw['createdAt'] as String).toUtc(),
          updatedAt: DateTime.parse(raw['updatedAt'] as String).toUtc(),
        );

        await _db.into(_db.reminders).insert(companion);
        remindersRestored++;
      }

      // Restore Settings
      int settingsRestored = 0;
      for (final raw in rawSettings) {
        final key = raw['key'] as String;
        final value = raw['value'] as String;

        // Keep currency as LKR permanently
        if (key == 'currency_code' &&
            value != AppConstants.defaultCurrencyCode) {
          continue;
        }

        await _db
            .into(_db.appSettings)
            .insertOnConflictUpdate(
              AppSettingsCompanion.insert(key: key, value: value),
            );
        settingsRestored++;
      }

      return RestoreResult(
        categoriesRestored: categoriesRestored,
        transactionsRestored: transactionsRestored,
        budgetsRestored: budgetsRestored,
        remindersRestored: remindersRestored,
        settingsRestored: settingsRestored,
      );
    });
  }
}
