import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/reminders/data/reminder_providers.dart';
import '../features/transactions/data/transaction_providers.dart';
import 'app.dart';

Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();

  final container = ProviderContainer();
  try {
    // 1. Reconcile any notification reply expenses entered while Flutter was closed.
    final scheduler = container.read(androidReminderSchedulerProvider);
    await container
        .read(transactionRepositoryProvider)
        .syncPendingNotificationExpenses(scheduler);

    // 2. Re-arm native alarms from the Drift database after process death / reboot.
    await container.read(reminderActionsProvider).resyncAll();
  } catch (_) {
    // Background reconciliation failures must not block app launch; manual entry still works.
  }

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const MoneyManagerApp(),
    ),
  );
}
