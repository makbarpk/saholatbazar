
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'services/api_service.dart';
import 'state/app_state.dart';
import 'screens/app_shell.dart';

const brandMaroon = Color(0xFF6D1735);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final api = ApiService();
  final state = AppState(api);

  await state.restoreSession();

  runApp(
    ChangeNotifierProvider.value(
      value: state,
      child: const SaholatBazarApp(),
    ),
  );
}

class SaholatBazarApp extends StatelessWidget {
  const SaholatBazarApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Saholat Bazar',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: brandMaroon,
          primary: brandMaroon,
        ),
        scaffoldBackgroundColor: const Color(0xFFF8F6F7),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: brandMaroon,
          elevation: 0,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(
              color: Color(0xFFE7DDE1),
            ),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(
              color: Color(0xFFE7DDE1),
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(
              color: brandMaroon,
              width: 1.5,
            ),
          ),
        ),
      ),

      // App opens directly without forcing login.
      home: const AppShell(),
    );
  }
}
