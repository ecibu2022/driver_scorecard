import 'package:driver_scorecard/core/settings/theme_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('follows the phone until the driver picks', () async {
    final c = ThemeCubit(MemorySettingsStore());
    await c.load();
    expect(c.state, ThemeMode.system);
  });

  test('the choice is saved and comes back next launch', () async {
    final store = MemorySettingsStore();
    await ThemeCubit(store).set(ThemeMode.dark);

    final next = ThemeCubit(store);
    await next.load();
    expect(next.state, ThemeMode.dark);
  });

  test('a corrupt value falls back to the phone setting', () async {
    final store = MemorySettingsStore()..values = {'theme_mode': 'purple'};
    final c = ThemeCubit(store);
    await c.load();
    expect(c.state, ThemeMode.system);
  });
}
