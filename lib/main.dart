import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';

import 'screens/root_shell.dart';
import 'screens/startup_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp();
  } catch (_) {
    // Keep app booting even when Firebase is not fully configured on a platform.
  }
  runApp(const EcoSortApp());
}

class EcoSortApp extends StatelessWidget {
  const EcoSortApp({super.key});

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF2D1676);
    const bg = Color(0xFFFAFAFC);

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'ECOMeSort',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: bg,
        colorScheme: ColorScheme.fromSeed(seedColor: green),
        appBarTheme: const AppBarTheme(
          backgroundColor: green,
          elevation: 0,
          centerTitle: true,
          foregroundColor: Colors.white,
          titleTextStyle: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: const Color(0xFFF8F6FD),
          indicatorColor: green.withOpacity(0.16),
          iconTheme: WidgetStateProperty.resolveWith((states) {
            return IconThemeData(
              color: states.contains(WidgetState.selected)
                  ? green
                  : const Color(0xFFB4B1BA),
            );
          }),
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            return TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: states.contains(WidgetState.selected)
                  ? green
                  : const Color(0xFFB4B1BA),
            );
          }),
        ),
      ),
      home: const StartupScreen(next: RootShell()),
    );
  }
}
