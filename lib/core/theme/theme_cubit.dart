import 'package:bloc/bloc.dart';
import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import '../data/hive_database.dart';

class ThemeCubit extends Cubit<ThemeMode> {
  static const String _themeModeKey = 'theme_mode';

  ThemeCubit({ThemeMode initialMode = ThemeMode.light}) : super(initialMode);

  void loadTheme() {
    if (!Hive.isBoxOpen(HiveDatabase.settingsBoxName)) return;
    final raw = HiveDatabase.settingsBox.get(_themeModeKey) as String?;
    emit(_parseMode(raw));
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    emit(mode);
    if (!Hive.isBoxOpen(HiveDatabase.settingsBoxName)) return;
    await HiveDatabase.settingsBox.put(_themeModeKey, _serializeMode(mode));
  }

  Future<void> toggleLightDark() async {
    final next = state == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    await setThemeMode(next);
  }

  static ThemeMode _parseMode(String? raw) => switch (raw) {
        'dark' => ThemeMode.dark,
        'system' => ThemeMode.system,
        _ => ThemeMode.light,
      };

  static String _serializeMode(ThemeMode mode) => switch (mode) {
        ThemeMode.dark => 'dark',
        ThemeMode.system => 'system',
        ThemeMode.light => 'light',
      };
}
