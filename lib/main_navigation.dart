// lib/main_navigation.dart
// FIX: File này bị thiếu - splash_screen.dart import nhưng không tồn tại
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app_provider.dart';
import 'view/auth/login_screen.dart';
import 'view/main_screen.dart';

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasData && snapshot.data != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) async {
            if (!mounted) return;
            final provider = context.read<AppProvider>();
            if (provider.currentUser == null) {
              await provider.loadUserData(snapshot.data!.uid);
              await provider.refreshLocation();
            }
          });
          return const MainScreen();
        }

        return const LoginScreen();
      },
    );
  }
}