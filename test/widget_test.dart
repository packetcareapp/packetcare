import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paket_care/config/app_theme.dart';
import 'package:paket_care/providers/providers.dart';
import 'package:paket_care/widgets/layout_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('light and dark themes use matching brightness and surfaces', () {
    expect(AppTheme.light.brightness, Brightness.light);
    expect(AppTheme.light.colorScheme.surface, AppColors.surface);
    expect(AppTheme.light.colorScheme.outlineVariant, AppColors.divider);
    expect(
      AppTheme.light.colorScheme.onSurfaceVariant,
      AppColors.textSecondary,
    );
    expect(AppTheme.dark.brightness, Brightness.dark);
    expect(AppTheme.dark.colorScheme.surface, AppColors.darkSurface);
    expect(AppTheme.dark.colorScheme.outlineVariant, AppColors.darkDivider);
    expect(
      AppTheme.dark.colorScheme.onSurfaceVariant,
      AppColors.darkTextSecondary,
    );
  });

  test('theme provider starts from the preloaded preference', () async {
    SharedPreferences.setMockInitialValues({'paketcare_theme_mode': 'dark'});
    final container = ProviderContainer(
      overrides: [initialThemeModeProvider.overrideWithValue(ThemeMode.dark)],
    );
    addTearDown(container.dispose);

    expect(container.read(themeModeProvider), ThemeMode.dark);
    await Future<void>.delayed(Duration.zero);
    expect(container.read(themeModeProvider), ThemeMode.dark);
  });

  test('user theme selection wins over an in-flight preference load', () async {
    SharedPreferences.setMockInitialValues({'paketcare_theme_mode': 'dark'});
    final notifier = ThemeModeNotifier();

    await notifier.setThemeMode(ThemeMode.light);
    await Future<void>.delayed(Duration.zero);

    expect(notifier.state, ThemeMode.light);
  });

  testWidgets('auth and dashboard panels follow the active theme', (
    tester,
  ) async {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: theme.brightness == Brightness.dark
              ? ThemeMode.dark
              : ThemeMode.light,
          themeAnimationDuration: Duration.zero,
          home: const AuthLayout(
            title: 'Sign in',
            subtitle: 'Welcome back',
            child: SizedBox(),
          ),
        ),
      );
      final authPanel = tester.widget<Container>(
        find.byKey(const Key('auth-content-surface')),
      );
      expect(
        (authPanel.decoration! as BoxDecoration).color,
        theme.colorScheme.surfaceContainerLow,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: theme.brightness == Brightness.dark
              ? ThemeMode.dark
              : ThemeMode.light,
          themeAnimationDuration: Duration.zero,
          home: const HeroScrollPage(hero: SizedBox(height: 40), children: []),
        ),
      );
      final dashboardPanel = tester.widget<Container>(
        find.byKey(const Key('dashboard-content-surface')),
      );
      expect(
        (dashboardPanel.decoration! as BoxDecoration).color,
        theme.colorScheme.surfaceContainerLow,
      );
    }
  });

  testWidgets('tab shell and controls use the active color roles', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);

    for (final theme in [AppTheme.light, AppTheme.dark]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: theme.brightness == Brightness.dark
              ? ThemeMode.dark
              : ThemeMode.light,
          themeAnimationDuration: Duration.zero,
          home: Scaffold(
            body: ShellTabPage(
              header: const PageHeaderBar(title: 'Test'),
              body: Column(
                children: [
                  AppSearchBar(controller: controller),
                  RoleSelectTile(
                    icon: Icons.person_outline,
                    title: 'Test role',
                    subtitle: 'Theme check',
                    selected: true,
                    onTap: () {},
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      final shell = tester.widget<ColoredBox>(
        find.byKey(const Key('shell-tab-page-background')),
      );
      expect(shell.color, theme.scaffoldBackgroundColor);

      final header = tester.widget<Material>(
        find.descendant(
          of: find.byType(PageHeaderBar),
          matching: find.byType(Material),
        ),
      );
      expect(header.color, theme.colorScheme.surface);

      final searchSurface = tester.widget<Container>(
        find.byKey(const Key('app-search-surface')),
      );
      expect(
        (searchSurface.decoration! as BoxDecoration).color,
        theme.colorScheme.surface,
      );

      final roleSurface = tester.widget<Container>(
        find.byKey(const ValueKey('role-select-Test role')),
      );
      expect(
        (roleSurface.decoration! as BoxDecoration).color,
        theme.colorScheme.primaryContainer,
      );
    }
  });

  testWidgets('PageHeaderBar maintains consistent 68px content height and subtitle', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: PageHeaderBar(title: 'Family Members'),
        ),
      ),
    );

    expect(find.text('Family Members'), findsOneWidget);
    expect(find.text('Barangay Puyat, Carmen'), findsOneWidget);

    final sizedBox = tester.widget<SizedBox>(
      find.descendant(
        of: find.byType(PageHeaderBar),
        matching: find.byWidgetPredicate(
          (widget) => widget is SizedBox && widget.height == 68,
        ),
      ),
    );
    expect(sizedBox.height, equals(68));
  });
}
