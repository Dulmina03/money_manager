import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_provider.dart';
import 'csv_export_service.dart';
import 'json_backup_service.dart';

final csvExportServiceProvider = Provider<CsvExportService>((ref) {
  return const CsvExportService();
});

final jsonBackupServiceProvider = Provider<JsonBackupService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return JsonBackupService(db);
});
