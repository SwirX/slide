import 'package:flutter/material.dart';
import 'package:slide/app/routes.dart';
import 'package:slide/ui/theme/design.dart';

class AppTypography {
  static const String defaultFamily = 'Inter';

  static const TextStyle sidebarHeading = TextStyle(
    fontFamily: defaultFamily,
    fontSize: 15,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.2,
    color: Colors.white,
  );

  static const TextStyle sectionLabel = TextStyle(
    fontFamily: defaultFamily,
    fontSize: 11,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.3,
    color: Colors.grey,
  );

  static const TextStyle controlValue = TextStyle(
    fontFamily: defaultFamily,
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: Colors.white70,
  );
}

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Slide',
      theme: ThemeData(
        fontFamily: AppTypography.defaultFamily,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepPurple,
          brightness: Brightness.dark,
        ),
        textTheme: Typography.material2021().white.copyWith(
              titleMedium: const TextStyle(
                fontFamily: AppTypography.defaultFamily,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.2,
              ),
              labelSmall: const TextStyle(
                fontFamily: AppTypography.defaultFamily,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.2,
              ),
            ),
        // Settings toggles follow the editor's accent instead of the seed.
        switchTheme: SwitchThemeData(
          thumbColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? Colors.white
                : Colors.white54,
          ),
          trackColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? Ds.accent
                : const Color(0xFF383838),
          ),
          trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
        ),
        // Rounded, borderless surfaces everywhere: popups, dialogs,
        // snackbars and tooltips share the same soft language.
        popupMenuTheme: PopupMenuThemeData(
          color: const Color(0xFF232327),
          surfaceTintColor: Colors.transparent,
          elevation: 10,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.white.withValues(alpha: 0.07)),
          ),
          textStyle: const TextStyle(fontSize: 13, color: Colors.white),
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: const Color(0xFF232327),
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF2A2A2E),
          contentTextStyle:
              const TextStyle(fontSize: 13, color: Colors.white),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        tooltipTheme: TooltipThemeData(
          decoration: BoxDecoration(
            color: const Color(0xFF0F0F12),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          textStyle: const TextStyle(
              fontSize: 11,
              height: 1.25,
              color: Colors.white70,
              fontFamily: AppTypography.defaultFamily),
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          margin: const EdgeInsets.all(4),
          preferBelow: true,
          waitDuration: const Duration(milliseconds: 400),
        ),
      ),
      routes: routes,
    );
  }
}
