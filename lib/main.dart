import 'package:flutter/material.dart';
import 'services/api_service.dart';
import 'theme/app_theme.dart';
import 'screens/login_screen.dart';
import 'screens/main_shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SiRusunawaApp());
}

class SiRusunawaApp extends StatefulWidget {
  const SiRusunawaApp({super.key});

  @override
  State<SiRusunawaApp> createState() => _SiRusunawaAppState();
}

class _SiRusunawaAppState extends State<SiRusunawaApp> {
  Map<String, dynamic>? _user;
  bool _checkingSession = true;

  @override
  void initState() {
    super.initState();
    _checkSession();
  }

  Future<void> _checkSession() async {
    try {
      final token = await ApiService.getToken();
      if (token != null && token.isNotEmpty) {
        final me = await ApiService.getMe();
        if (me['user'] is Map) {
          _user = Map<String, dynamic>.from(me['user'] as Map);
        }
      }
    } catch (_) {}
    if (mounted) {
      setState(() => _checkingSession = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SI-RUSUNAWA',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: AppColors.bgCream,
        colorScheme: ColorScheme.fromSeed(seedColor: AppColors.primaryNavy),
      ),
      home: _checkingSession
          ? const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            )
          : (_user != null
              ? MainShell(user: _user!)
              : const LoginScreen()),
    );
  }
}
