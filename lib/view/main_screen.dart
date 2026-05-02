import 'package:appcaucuu/app_provider.dart';
import 'package:appcaucuu/service/emergency_service.dart';
import 'package:appcaucuu/theme/constant.dart';
import 'package:appcaucuu/trang_chu_tab.dart';
import 'package:appcaucuu/view/account_screen.dart';
import 'package:appcaucuu/view/ai_screen.dart';
import 'package:appcaucuu/view/notifications_screen.dart';
import 'package:appcaucuu/view/tao_tin_tab.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:appcaucuu/theme/constant.dart';


class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _currentIndex = 0;

  final List<Widget> _tabs = [
    const TrangChuTab(),
    const TaoTinTab(),
    const AiScreen(),
    const NotificationsScreen(),
    const AccountScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _listenToNotifications();
  }

  void _listenToNotifications() {
    final user = context.read<AppProvider>().currentUser;
    if (user == null) return;

    EmergencyService.instance
        .getUserNotifications(user.uid)
        .listen((notifications) {
      final unread = notifications.where((n) => !n.isRead).length;
      context.read<AppProvider>().setNotificationCount(unread);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _tabs,
      ),
      bottomNavigationBar: Consumer<AppProvider>(
        builder: (context, provider, _) {
          return Container(
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.08),
                  blurRadius: 12,
                  offset: const Offset(0, -3),
                ),
              ],
            ),
            child: SafeArea(
              child: BottomNavigationBar(
                currentIndex: _currentIndex,
                onTap: (index) => setState(() => _currentIndex = index),
                type: BottomNavigationBarType.fixed,
                selectedItemColor: AppColors.primary,
                unselectedItemColor: AppColors.textSecondary,
                selectedFontSize: 11,
                unselectedFontSize: 11,
                backgroundColor: Colors.transparent,
                elevation: 0,
                items: [
                  const BottomNavigationBarItem(
                    icon: Icon(Icons.home_outlined),
                    activeIcon: Icon(Icons.home),
                    label: 'Trang chủ',
                  ),
                  const BottomNavigationBarItem(
                    icon: Icon(Icons.add_circle_outline),
                    activeIcon: Icon(Icons.add_circle),
                    label: 'Tạo tin',
                  ),
                  const BottomNavigationBarItem(
                    icon: Icon(Icons.smart_toy_outlined),
                    activeIcon: Icon(Icons.smart_toy),
                    label: 'AI',
                  ),
                  BottomNavigationBarItem(
                    icon: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        const Icon(Icons.notifications_outlined),
                        if (provider.notificationCount > 0)
                          Positioned(
                            top: -4,
                            right: -6,
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: const BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                              ),
                              child: Text(
                                provider.notificationCount > 9
                                    ? '9+'
                                    : '${provider.notificationCount}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    activeIcon: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        const Icon(Icons.notifications),
                        if (provider.notificationCount > 0)
                          Positioned(
                            top: -4,
                            right: -6,
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                              child: Text(
                                provider.notificationCount > 9
                                    ? '9+'
                                    : '${provider.notificationCount}',
                                style: const TextStyle(
                                  color: AppColors.primary,
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    label: 'Thông báo',
                  ),
                  const BottomNavigationBarItem(
                    icon: Icon(Icons.person_outlined),
                    activeIcon: Icon(Icons.person),
                    label: 'Tài khoản',
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}