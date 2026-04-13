import 'package:flutter/material.dart';
import 'screens/login_page.dart';
import 'theme/app_theme_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppThemeController.loadForCurrentUser();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: AppThemeController.themeMode,
      builder: (context, mode, _) {
        return MaterialApp(
          title: 'Luminote',
          debugShowCheckedModeBanner: false,
          themeMode: mode,
          theme: ThemeData(
            useMaterial3: true,
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF1976D2),
              brightness: Brightness.light,
            ),
            scaffoldBackgroundColor: Colors.white,
            appBarTheme: const AppBarTheme(
              backgroundColor: Colors.white,
              foregroundColor: Color(0xFF0D47A1),
              elevation: 0,
            ),
          ),
          darkTheme: ThemeData(
            useMaterial3: true,
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF616161),
              brightness: Brightness.dark,
            ),
            scaffoldBackgroundColor: const Color(0xFF1F1F1F),
            cardColor: const Color(0xFF2B2B2B),
            appBarTheme: const AppBarTheme(
              backgroundColor: Color(0xFF242424),
              foregroundColor: Colors.white,
              elevation: 0,
            ),
          ),
          home: const LoginPage(),
        );
      },
    );
  }
}
     