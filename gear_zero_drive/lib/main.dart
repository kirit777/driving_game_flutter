import 'package:flutter/material.dart';
import 'core/theme/app_theme.dart';
import 'screens/bootstrap_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const GearZeroDriveApp());
}

class GearZeroDriveApp extends StatelessWidget {
  const GearZeroDriveApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GearZero Drive',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: const BootstrapScreen(),
    );
  }
}