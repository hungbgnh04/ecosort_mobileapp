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
    const green = Color(0xFF19E35A);
    const bg = Color(0xFFF6F8F7);

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'ECOMeSort',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: bg,
        colorScheme: ColorScheme.fromSeed(seedColor: green),
        appBarTheme: const AppBarTheme(
          backgroundColor: bg,
          elevation: 0,
          centerTitle: true,
          titleTextStyle: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Colors.black,
          ),
        ),
      ),
      home: const StartupScreen(next: RootShell()),
    );
  }
}
