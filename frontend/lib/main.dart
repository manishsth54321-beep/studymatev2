import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'screens/auth/login_screen.dart';
import 'screens/home_shell.dart';
import 'services/api_service.dart';
import 'services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.instance.initialize();
  runApp(const StudyMateApp());
}

/// Root StudyMate Material 3 application.
class StudyMateApp extends StatefulWidget {
  const StudyMateApp({super.key});

  @override
  State<StudyMateApp> createState() => _StudyMateAppState();
}

class _StudyMateAppState extends State<StudyMateApp> {
  final ApiService _apiService = ApiService();
  bool _checkingSession = true;
  bool _isAuthenticated = false;

  @override
  void initState() {
    super.initState();
    _restoreAuthSession();
  }

  Future<void> _restoreAuthSession() async {
    final session = await _apiService.restoreSession();
    if (!mounted) return;
    setState(() {
      _isAuthenticated = session != null;
      _checkingSession = false;
    });
  }

  void _handleAuthenticated() {
    setState(() => _isAuthenticated = true);
  }

  void _handleSignedOut() {
    setState(() => _isAuthenticated = false);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'StudyMate',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: _checkingSession
          ? const Scaffold(
              backgroundColor: AppTheme.deepNavy,
              body: Center(
                child: CircularProgressIndicator(color: AppTheme.warmAmber),
              ),
            )
          : _isAuthenticated
              ? HomeShell(
                  apiService: _apiService,
                  onSignedOut: _handleSignedOut,
                )
              : LoginScreen(
                  apiService: _apiService,
                  onAuthenticated: _handleAuthenticated,
                ),
    );
  }
}
