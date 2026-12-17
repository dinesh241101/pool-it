import 'package:chucker_flutter/chucker_flutter.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'core/theme/app_theme.dart';
import 'providers/auth_provider.dart';
import 'screens/home/home_screen.dart';
import 'screens/onboarding/welcome_screen.dart';
import 'screens/splash_screen.dart';

class RideMateApp extends StatelessWidget {
  const RideMateApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pool-It',
      debugShowCheckedModeBanner: false,
      navigatorKey: ChuckerFlutter.navigatorKey,
      theme: AppTheme.lightTheme,
      home: const SplashScreen(),
      routes: {'/auth': (context) => const AuthGate()},
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();

    // Wait for session restore to complete before deciding where to go.
    // This prevents a flash of the login screen (or a blank screen) when the
    // app is reopened and Supabase is still restoring the persisted session.
    if (!authProvider.isInitialized) {
      return const _AuthLoadingScreen();
    }

    if (authProvider.isLoggedIn) {
      return const HomeScreen();
    }
    return const WelcomeScreen();
  }
}

class _AuthLoadingScreen extends StatelessWidget {
  const _AuthLoadingScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF43A047), Color(0xFF2E7D32), Color(0xFF1B5E20)],
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Icon(Icons.directions_car, size: 80, color: Colors.white),
            ),
            const SizedBox(height: 24),
            const Text(
              'Pool-It',
              style: TextStyle(fontSize: 36, fontWeight: FontWeight.bold, color: Colors.white, letterSpacing: 2),
            ),
            const SizedBox(height: 8),
            Text(
              'Smart Car Pooling',
              style: TextStyle(fontSize: 16, color: Colors.white.withValues(alpha: 0.8), letterSpacing: 1),
            ),
            const SizedBox(height: 48),
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white.withValues(alpha: 0.7)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
