import 'package:material_ui/material_ui.dart';

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  return ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xFF257DE0),
      brightness: brightness,
      surface: dark ? const Color(0xFF191919) : Colors.white,
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
    ),
  );
}

/// Blue for money in, orange for money out: a pair that stays distinct for
/// colour-blind readers, which green and red do not.
Color incomeColor(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? const Color(0xFF338CED)
    : const Color(0xFF257DE0);

Color expenseColor(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? const Color(0xFFE76624)
    : const Color(0xFFF47230);
