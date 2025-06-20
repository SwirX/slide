import 'package:flutter/material.dart';
import 'package:slide/app/routes.dart';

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
      ),
      routes: routes,
    );
  }
}
