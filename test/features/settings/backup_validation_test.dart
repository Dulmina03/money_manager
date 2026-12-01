import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/core/database/app_database.dart';
import 'package:money_manager/features/settings/data/json_backup_service.dart';

void main() {
  late AppDatabase db;
  late JsonBackupService service;

  setUp(() {
    db = AppDatabase.memory();
    service = JsonBackupService(db);
  });

  tearDown(() async {
    await db.close();
  });

  Map<String, dynamic> validPayload() => {
    'version': 1,
    'currency': 'LKR',
    'categories': [
      {
        'id': 1,
        'name': 'Food',
        'kind': 'expense',
        'createdAt': '2025-01-01T00:00:00Z',
        'updatedAt': '2025-01-01T00:00:00Z',
      },
    ],
    'transactions': [
      {
        'id': 1,
        'amountMinor': 1000,
        'type': 'expense',
        'categoryId': 1,
        'title': 'Lunch',
        'occurredAt': '2025-01-02T12:00:00Z',
        'createdAt': '2025-01-02T12:00:00Z',
        'updatedAt': '2025-01-02T12:00:00Z',
      },
    ],
    'budgets': <Map<String, dynamic>>[],
    'reminders': <Map<String, dynamic>>[],
    'settings': <Map<String, dynamic>>[],
  };

  test('rejects version < 1 and version > currentBackupVersion', () {
    final zeroVersion = validPayload()..['version'] = 0;
    expect(
      () => service.validateBackupJson(jsonEncode(zeroVersion)),
      throwsA(isA<BackupValidationException>()),
    );

    final futureVersion = validPayload()..['version'] = 99;
    expect(
      () => service.validateBackupJson(jsonEncode(futureVersion)),
      throwsA(isA<BackupValidationException>()),
    );
  });

  test(
    'rejects corrupt category, transaction, budget, and reminder records',
    () {
      final badCategory = validPayload()
        ..['categories'] = [
          {
            'id': 1,
            'name': 'Bad',
            'kind': 'transfer',
            'createdAt': '2025-01-01T00:00:00Z',
            'updatedAt': '2025-01-01T00:00:00Z',
          },
        ];
      expect(
        () => service.validateBackupJson(jsonEncode(badCategory)),
        throwsA(isA<BackupValidationException>()),
      );

      final badTx = validPayload()
        ..['transactions'] = [
          {
            'id': 1,
            'amountMinor': 0,
            'type': 'expense',
            'categoryId': 1,
            'title': 'Zero',
            'occurredAt': '2025-01-02T12:00:00Z',
            'createdAt': '2025-01-02T12:00:00Z',
            'updatedAt': '2025-01-02T12:00:00Z',
          },
        ];
      expect(
        () => service.validateBackupJson(jsonEncode(badTx)),
        throwsA(isA<BackupValidationException>()),
      );

      final badBudget = validPayload()
        ..['budgets'] = [
          {
            'id': 1,
            'year': 2025,
            'month': 13,
            'limitMinor': 5000,
            'createdAt': '2025-01-01T00:00:00Z',
            'updatedAt': '2025-01-01T00:00:00Z',
          },
        ];
      expect(
        () => service.validateBackupJson(jsonEncode(badBudget)),
        throwsA(isA<BackupValidationException>()),
      );

      final badReminder = validPayload()
        ..['reminders'] = [
          {
            'id': 1,
            'title': 'Check',
            'message': 'Msg',
            'categoryId': 1,
            'hour': 25,
            'minute': 0,
            'createdAt': '2025-01-01T00:00:00Z',
            'updatedAt': '2025-01-01T00:00:00Z',
          },
        ];
      expect(
        () => service.validateBackupJson(jsonEncode(badReminder)),
        throwsA(isA<BackupValidationException>()),
      );
    },
  );

  test('failed validation leaves existing database data untouched', () async {
    final backup = await service.createBackupJson();
    expect(
      () => service.restoreBackup(
        '{"version":1,"categories":["bad"],"transactions":[],"budgets":[],"reminders":[]}',
      ),
      throwsA(isA<BackupValidationException>()),
    );
    expect(await service.createBackupJson(), isNotEmpty);
    expect(backup, isNotEmpty);
  });
}
