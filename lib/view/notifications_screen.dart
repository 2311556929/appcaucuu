// lib/view/notifications_screen.dart
import 'package:appcaucuu/app_provider.dart';
import 'package:appcaucuu/service/firestore_service.dart';
import 'package:appcaucuu/theme/constant.dart';
import 'package:appcaucuu/view/sos_active_screen.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _firestoreService = FirestoreService();

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AppProvider>().currentUser;

    if (user == null) {
      return const Scaffold(body: Center(child: Text('Vui lòng đăng nhập')));
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.notifications_active, size: 20),
            SizedBox(width: 8),
            Text('Thông Báo'),
          ],
        ),
        automaticallyImplyLeading: false,
        actions: [
          TextButton(
            onPressed: () => _markAllRead(user.uid),
            child: const Text('Đọc tất cả', style: TextStyle(color: Colors.white, fontSize: 13)),
          ),
        ],
      ),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        // REALTIME: stream trực tiếp từ Firestore
        stream: _firestoreService.getUserNotifications(user.uid),
        builder: (context, snapshot) {
          // Realtime indicator
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: AppColors.primary));
          }

          final notifications = snapshot.data ?? [];

          // Cập nhật badge count realtime
          WidgetsBinding.instance.addPostFrameCallback((_) {
            final unread = notifications.where((n) => !(n['isRead'] ?? false)).length;
            context.read<AppProvider>().setNotificationCount(unread);
          });

          if (notifications.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.notifications_off_outlined, size: 80, color: Colors.grey.shade300),
                  const SizedBox(height: 16),
                  const Text('Chưa có thông báo nào',
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 16, fontWeight: FontWeight.w500)),
                  const SizedBox(height: 8),
                  const Text('Thông báo cầu cứu từ người xung quanh sẽ hiện ở đây',
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                      textAlign: TextAlign.center),
                ],
              ),
            );
          }

          // Group by date
          final today = DateTime.now();
          final todayNotifs = notifications.where((n) {
            final ts = n['createdAt'];
            if (ts == null) return false;
            final dt = (ts as Timestamp).toDate();
            return dt.day == today.day && dt.month == today.month && dt.year == today.year;
          }).toList();
          final olderNotifs = notifications.where((n) {
            final ts = n['createdAt'];
            if (ts == null) return false;
            final dt = (ts as Timestamp).toDate();
            return !(dt.day == today.day && dt.month == today.month && dt.year == today.year);
          }).toList();

          return RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () async {}, // Firestore stream tự refresh
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (todayNotifs.isNotEmpty) ...[
                  _sectionLabel('Hôm nay'),
                  ...todayNotifs.map((n) => _NotifCard(
                    notif: n,
                    onTap: () => _handleTap(context, n, user.uid),
                  )),
                ],
                if (olderNotifs.isNotEmpty) ...[
                  _sectionLabel('Trước đó'),
                  ...olderNotifs.map((n) => _NotifCard(
                    notif: n,
                    onTap: () => _handleTap(context, n, user.uid),
                  )),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _sectionLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 4),
      child: Text(label,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold,
              color: AppColors.textSecondary, letterSpacing: 1)),
    );
  }

  Future<void> _markAllRead(String uid) async {
    final snap = await FirebaseFirestore.instance
        .collection('notifications')
        .where('targetUid', isEqualTo: uid)
        .where('isRead', isEqualTo: false)
        .get();

    for (final doc in snap.docs) {
      doc.reference.update({'isRead': true});
    }
  }

  void _handleTap(BuildContext context, Map<String, dynamic> notif, String userId) async {
    // Mark as read
    if (notif['id'] != null && !(notif['isRead'] ?? false)) {
      await _firestoreService.markNotificationRead(notif['id']);
    }

    if (!context.mounted) return;

    if (notif['type'] == 'sos' && notif['sosId'] != null) {
      final sos = await _firestoreService.getSosById(notif['sosId']);
      if (sos == null || !context.mounted) return;

      Navigator.push(context, MaterialPageRoute(
        builder: (_) => SosAlertScreen(
          sosId: sos.id,
          userName: sos.userName,
          userPhone: sos.userPhone,
          userEmail: sos.userEmail,
          latitude: sos.latitude,
          longitude: sos.longitude,
        ),
      ));
    }
  }
}

class _NotifCard extends StatelessWidget {
  final Map<String, dynamic> notif;
  final VoidCallback onTap;

  const _NotifCard({required this.notif, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isSos = notif['type'] == 'sos';
    final isRead = notif['isRead'] ?? false;
    final ts = notif['createdAt'];
    String timeStr = '';
    if (ts != null) {
      try {
        final dt = (ts as Timestamp).toDate();
        timeStr = DateFormat('HH:mm dd/MM').format(dt);
      } catch (_) {}
    }

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isRead ? Colors.white : AppColors.primaryLight.withOpacity(0.5),
          borderRadius: BorderRadius.circular(14),
          border: isSos && !isRead
              ? Border.all(color: AppColors.primary.withOpacity(0.4), width: 1.5)
              : null,
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 6)],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Icon
            Container(
              width: 46, height: 46,
              decoration: BoxDecoration(
                color: isSos ? AppColors.primary : Colors.blue.shade600,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                isSos ? Icons.warning_amber : Icons.notifications,
                color: Colors.white, size: 22,
              ),
            ),
            const SizedBox(width: 12),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(notif['title'] ?? '',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14,
                              color: isRead ? AppColors.textPrimary : AppColors.primary),
                        ),
                      ),
                      Text(timeStr, style: const TextStyle(color: AppColors.textSecondary, fontSize: 11)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(notif['body'] ?? '',
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 13, height: 1.4)),
                  if (isSos) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                          color: AppColors.primary, borderRadius: BorderRadius.circular(8)),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.visibility, color: Colors.white, size: 12),
                          SizedBox(width: 4),
                          Text('Xem chi tiết →',
                              style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),

            if (!isRead) ...[
              const SizedBox(width: 8),
              Container(
                width: 10, height: 10,
                decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
              ),
            ],
          ],
        ),
      ),
    );
  }
}