import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/reminders/data/reminder_providers.dart';
import '../features/transactions/data/transaction_providers.dart';
import 'app.dart';

Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();

  final container = ProviderContainer();

  // Run UI initialization immediately so the app frame renders without waiting
  // for asynchronous background alarms and pending notification reconciliation.
  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const MoneyManagerApp(),
    ),
  );

  // Background reconciliation runs concurrently without blocking first frame render:
  Future(() async {
    try {
      final scheduler = container.read(androidReminderSchedulerProvider);
      // Run pending notification reconciliation and alarm resync concurrently
      await Future.wait([
        container
            .read(transactionRepositoryProvider)
            .syncPendingNotificationExpenses(scheduler),
        container.read(reminderActionsProvider).resyncAll(),
      ]);
    } catch (e, stack) {
      debugPrint('Background bootstrap reconciliation error: $e');
      debugPrint('$stack');
    }
  });
}
