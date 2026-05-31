import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';

import 'config/app_theme.dart';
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
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'ECOMeSort',
      theme: EcoTheme.light,
      home: const StartupScreen(next: RootShell()),
    );
  }
}
