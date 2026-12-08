import 'package:flutter/material.dart';

/// Tabular (fixed-width) digits so numbers don't jiggle as they change.
const List<FontFeature> kTabular = [FontFeature.tabularFigures()];

ThemeData buildTheme(Brightness brightness) {
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF3949AB),
    brightness: brightness,
  );
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    visualDensity: VisualDensity.compact,
    listTileTheme: const ListTileThemeData(dense: true),
    appBarTheme: const AppBarTheme(centerTitle: false),
  );
}

/// Gain / loss colours that read well in light and dark mode.
extension MarketColors on BuildContext {
  bool get _dark => Theme.of(this).brightness == Brightness.dark;
  Color get gain => _dark ? const Color(0xFF4CD787) : const Color(0xFF16803C);
  Color get loss => _dark ? const Color(0xFFFF6B6B) : const Color(0xFFC62828);
  Color get neutral => Theme.of(this).colorScheme.onSurfaceVariant;

  Color signColor(int value) =>
      value > 0 ? gain : (value < 0 ? loss : neutral);
}

/// Text style with tabular digits.
TextStyle numStyle(BuildContext context,
    {TextStyle? base, FontWeight? weight, Color? color, double? size}) {
  final b = base ?? Theme.of(context).textTheme.bodyMedium!;
  return b.copyWith(
    fontFeatures: kTabular,
    fontWeight: weight,
    color: color,
    fontSize: size,
  );
}
