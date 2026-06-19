// lib/main_navigation.dart
// FIX: File này bị thiếu - splash_screen.dart import nhưng không tồn tại
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app_provider.dart';
import 'service/silent_mode_service.dart';
import 'silent_mode/decoy_screens.dart';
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

          // FIX: đồng bộ với AuthWrapper - chặn bằng Silent Mode tại đây
          // để MainNavigation không trở thành lối tắt bỏ qua chế độ ẩn.
          return Consumer<SilentModeService>(
            builder: (context, silentMode, _) {
              if (silentMode.isSilentModeActive) {
                return _MainNavSilentGate(decoy: silentMode.selectedDecoy);
              }
              return const MainScreen();
            },
          );
        }

        return const LoginScreen();
      },
    );
  }
}

/// Giống _SilentModeGate trong main.dart: hiện màn hình ngụy trang +
/// nhấn giữ 2 giây góc trên-trái để thoát Silent Mode.
class _MainNavSilentGate extends StatelessWidget {
  final DecoyScreenType decoy;
  const _MainNavSilentGate({required this.decoy});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        DecoyScreenWrapper(type: decoy),
        Positioned(
          top: 0,
          left: 0,
          child: SafeArea(
            child: GestureDetector(
              onLongPress: () {
                SilentModeService.instance.deactivate();
              },
              child: Container(
                width: 56,
                height: 56,
                color: Colors.transparent,
              ),
            ),
          ),
        ),
      ],
    );
  }
}