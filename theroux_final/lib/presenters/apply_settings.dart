import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Holds the app's two theme colors, builds the [ThemeData] from them and
/// saves any change so it is restored the next time the app starts.
///
/// Call [load] once before `runApp`, then rebuild `MaterialApp` whenever this
/// notifies (e.g. with a `ListenableBuilder`).
class ApplySettings extends ChangeNotifier {
  ApplySettings._();
  static final ApplySettings instance = ApplySettings._();

  static const Color defaultPrimary = Color(0xFF800000); // Maroon
  static const Color defaultSecondary = Color(0xFFFFC72C); // Gold

  static const String _primaryKey = 'theme_primary_color';
  static const String _secondaryKey = 'theme_secondary_color';

  Color _primary = defaultPrimary;
  Color _secondary = defaultSecondary;

  Color get primaryColor => _primary;
  Color get secondaryColor => _secondary;

  bool get isDefault =>
      _primary == defaultPrimary && _secondary == defaultSecondary;

  /// Reads the saved colors. Falls back to maroon and gold if nothing has
  /// been saved yet.
  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final savedPrimary = prefs.getInt(_primaryKey);
    final savedSecondary = prefs.getInt(_secondaryKey);
    _primary = savedPrimary == null ? defaultPrimary : Color(savedPrimary);
    _secondary =
        savedSecondary == null ? defaultSecondary : Color(savedSecondary);
    notifyListeners();
  }

  Future<void> setPrimaryColor(Color color) async {
    if (color == _primary) return;
    _primary = color;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_primaryKey, color.toARGB32());
  }

  Future<void> setSecondaryColor(Color color) async {
    if (color == _secondary) return;
    _secondary = color;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_secondaryKey, color.toARGB32());
  }

  /// Goes back to maroon and gold and removes the saved colors.
  Future<void> resetToDefaults() async {
    _primary = defaultPrimary;
    _secondary = defaultSecondary;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_primaryKey);
    await prefs.remove(_secondaryKey);
  }

  /// Black or white, whichever is readable on [background].
  static Color onColor(Color background) =>
      ThemeData.estimateBrightnessForColor(background) == Brightness.dark
          ? Colors.white
          : Colors.black;

  /// The app theme built from the two chosen colors.
  ThemeData get theme {
    final onPrimary = onColor(_primary);
    final onSecondary = onColor(_secondary);

    final colorScheme = ColorScheme.fromSeed(
      seedColor: _primary,
      primary: _primary,
      onPrimary: onPrimary,
      secondary: _secondary,
      onSecondary: onSecondary,
      secondaryContainer: _secondary,
      onSecondaryContainer: onSecondary,
    );

    return ThemeData(
      colorScheme: colorScheme,
      appBarTheme: AppBarTheme(
        backgroundColor: _primary,
        foregroundColor: onPrimary,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: _primary,
        indicatorColor: _secondary,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? onSecondary
                : onPrimary,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            color: onPrimary,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.bold
                : FontWeight.normal,
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: _secondary,
        foregroundColor: onSecondary,
      ),
    );
  }
}
