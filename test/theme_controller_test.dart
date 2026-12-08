import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/app_theme.dart';
import 'package:trading_app/data/storage/key_value_store.dart';
import 'package:trading_app/domain/theme_controller.dart';

void main() {
  late InMemoryStore store;

  setUp(() => store = InMemoryStore());

  test('follows the device by default', () {
    expect(ThemeController(store).mode, ThemeMode.system);
  });

  test('a choice survives a restart', () {
    ThemeController(store).mode = ThemeMode.light;
    expect(ThemeController(store).mode, ThemeMode.light);
  });

  test('notifies once per actual change', () {
    final controller = ThemeController(store);
    var notifications = 0;
    controller.addListener(() => notifications++);

    controller.mode = ThemeMode.dark;
    controller.mode = ThemeMode.dark;
    expect(notifications, 1);
  });

  test('an unrecognised stored value falls back instead of throwing', () {
    store.write(ThemeController.storageKey, 'sepia');
    expect(ThemeController(store).mode, ThemeMode.system);
  });

  group('palettes', () {
    test('both register their colours as a theme extension', () {
      for (final theme in [AppTheme.light(), AppTheme.dark()]) {
        expect(theme.extension<AppColors>(), isNotNull);
      }
    });

    test('text roles sit on the right side of the background', () {
      // Light-mode text must be dark, and dark-mode text light — the bug this
      // guards is a role that was only ever eyeballed against one background.
      expect(ThemeData.estimateBrightnessForColor(AppColors.light.strong), Brightness.dark);
      expect(ThemeData.estimateBrightnessForColor(AppColors.dark.strong), Brightness.light);
    });

    test('the roles are ordered strong > muted > subtle > faint', () {
      for (final colors in [AppColors.dark, AppColors.light]) {
        final alphas = [colors.strong.a, colors.muted.a, colors.subtle.a, colors.faint.a];
        expect(
          alphas,
          orderedEquals(List.of(alphas)..sort((a, b) => b.compareTo(a))),
          reason: 'each step down the hierarchy must be more transparent',
        );
      }
    });

    test('lerp moves every role', () {
      final mid = AppColors.dark.lerp(AppColors.light, 0.5);
      expect(mid.up, isNot(AppColors.dark.up));
      expect(mid.strong, isNot(AppColors.dark.strong));
    });

    test('onFill picks readable text for both gain and loss buttons', () {
      for (final colors in [AppColors.dark, AppColors.light]) {
        for (final fill in [colors.up, colors.down]) {
          final text = colors.onFill(fill);
          expect(
            ThemeData.estimateBrightnessForColor(fill),
            isNot(ThemeData.estimateBrightnessForColor(text)),
          );
        }
      }
    });
  });
}
