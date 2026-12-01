import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../database/app_database.dart';
import '../database/database_provider.dart';

const String themeModeSettingsKey = 'theme_mode';

/// Parses a persisted theme-mode string, safely falling back to [ThemeMode.system].
ThemeMode parseThemeMode(String? raw) {
  switch (raw?.trim().toLowerCase()) {
    case 'light':
      return ThemeMode.light;
    case 'dark':
      return ThemeMode.dark;
    case 'system':
    default:
      return ThemeMode.system;
  }
}

/// Serializes [ThemeMode] for persistence in [AppSettings].
String serializeThemeMode(ThemeMode mode) {
  switch (mode) {
    case ThemeMode.light:
      return 'light';
    case ThemeMode.dark:
      return 'dark';
    case ThemeMode.system:
      return 'system';
  }
}

/// Reads the persisted [ThemeMode] from [AppDatabase.appSettings] safely.
Future<ThemeMode> loadPersistedThemeMode(AppDatabase db) async {
  try {
    final row = await (db.select(
      db.appSettings,
    )..where((s) => s.key.equals(themeModeSettingsKey))).getSingleOrNull();
    return parseThemeMode(row?.value);
  } catch (e) {
    debugPrint('Failed to load persisted theme mode: $e');
    return ThemeMode.system;
  }
}

/// Optional preloaded [ThemeMode] populated in `bootstrap.dart` to prevent startup flash.
final initialThemeModeProvider = Provider<ThemeMode?>((ref) => null);

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);

class ThemeModeNotifier extends Notifier<ThemeMode> {
  bool _hasUserOverride = false;

  @override
  ThemeMode build() {
    final preloaded = ref.watch(initialThemeModeProvider);
    if (preloaded != null) {
      return preloaded;
    }

    // Load asynchronously from SQLite when not preloaded (e.g., widget tests).
    Future.microtask(ensureLoaded);
    return ThemeMode.system;
  }

  Future<void> ensureLoaded() async {
    if (_hasUserOverride) return;
    final db = ref.read(appDatabaseProvider);
    final loaded = await loadPersistedThemeMode(db);
    if (!_hasUserOverride && ref.mounted) {
      state = loaded;
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _hasUserOverride = true;
    state = mode;
    try {
      final db = ref.read(appDatabaseProvider);
      await db
          .into(db.appSettings)
          .insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              key: themeModeSettingsKey,
              value: serializeThemeMode(mode),
            ),
          );
    } catch (e) {
      debugPrint('Failed to persist theme mode: $e');
    }
  }
}
