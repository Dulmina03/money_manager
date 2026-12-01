import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/theme_mode_provider.dart';
import '../core/utilities/startup_tracker.dart';
import '../features/categories/data/category_providers.dart';
import '../features/reminders/data/reminder_providers.dart';
import '../features/transactions/data/transaction_providers.dart';
import 'app.dart';

Future<void> bootstrap() async {
  StartupTracker.mark('BOOTSTRAP_START');
  WidgetsFlutterBinding.ensureInitialized();
  WidgetsBinding.instance.addPostFrameCallback((_) {
    StartupTracker.mark('FIRST_FRAME');
  });

  final container = ProviderContainer();

  // Concurrently warm up database connection and initial tab queries
  final now = DateTime.now();
  container.read(allCategoriesProvider);
  container.read(monthSummaryProvider((year: now.year, month: now.month)));
  container.read(recentTransactionsProvider);
  container.read(monthTransactionsProvider((year: now.year, month: now.month)));
  await container
      .read(themeModeProvider.notifier)
      .ensureLoaded()
      .timeout(const Duration(milliseconds: 300), onTimeout: () {});

  StartupTracker.mark('BEFORE_RUN_APP');
  // Run UI initialization immediately so the app frame renders without waiting
  // for asynchronous background alarms and pending notification reconciliation.
  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const MoneyManagerApp(),
    ),
  );
  StartupTracker.mark('AFTER_RUN_APP');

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
