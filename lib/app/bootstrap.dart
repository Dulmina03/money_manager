import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/reminders/data/reminder_providers.dart';
import 'app.dart';

Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();

  final container = ProviderContainer();
  try {
    // Re-arm native alarms from the Drift database after process death / reboot.
    await container.read(reminderActionsProvider).resyncAll();
  } catch (_) {
    // Scheduling failures must not block app launch; manual entry still works.
  }

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const MoneyManagerApp(),
    ),
  );
}
