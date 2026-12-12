import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Where device preferences live. Not driver data: kept across sign-out.
abstract interface class SettingsStore {
  Future<Map<String, Object?>> read();
  Future<void> write(Map<String, Object?> values);
}

/// A small JSON file in the app's private storage.
class FileSettingsStore implements SettingsStore {
  Future<File> _file() async => File(
    p.join((await getApplicationSupportDirectory()).path, 'settings.json'),
  );

  @override
  Future<Map<String, Object?>> read() async {
    try {
      final f = await _file();
      if (!await f.exists()) return {};
      final decoded = jsonDecode(await f.readAsString());
      return decoded is Map<String, Object?> ? decoded : {};
    } on Exception {
      return {}; // unreadable settings fall back to defaults
    }
  }

  @override
  Future<void> write(Map<String, Object?> values) async {
    final f = await _file();
    await f.writeAsString(jsonEncode(values), flush: true);
  }
}

class MemorySettingsStore implements SettingsStore {
  Map<String, Object?> values = {};

  @override
  Future<Map<String, Object?>> read() async => Map.of(values);

  @override
  Future<void> write(Map<String, Object?> v) async => values = Map.of(v);
}

/// Light, dark, or follow the phone.
class ThemeCubit extends Cubit<ThemeMode> {
  ThemeCubit(this._store) : super(ThemeMode.system);

  final SettingsStore _store;
  static const _key = 'theme_mode';

  Future<void> load() async {
    final saved = (await _store.read())[_key];
    final mode = ThemeMode.values.where((m) => m.name == saved).firstOrNull;
    if (mode != null && !isClosed) emit(mode);
  }

  Future<void> set(ThemeMode mode) async {
    emit(mode);
    final values = await _store.read();
    values[_key] = mode.name;
    await _store.write(values);
  }
}
