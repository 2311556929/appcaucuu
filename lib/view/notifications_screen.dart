// lib/view/notifications_screen.dart
// ===================================================
// FIX LỖI: failed-precondition / requires an index
// GIẢI PHÁP: Xóa .orderBy() khỏi Firestore query
//            Sort dữ liệu ở client thay vì server
// ===================================================
import 'package:appcaucuu/app_provider.dart';
import 'package:appcaucuu/theme/constant.dart';
import 'package:appcaucuu/view/sos_active_screen.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {

  // ✅ FIX: CHỈ dùng .where() - KHÔNG .orderBy() → không cần composite index
  Stream<QuerySnapshot> _buildStream(String uid) {
    return FirebaseFirestore.instance
        .collection('notifications')
        .where('targetUid', isEqualTo: uid)
        .limit(50)
        .snapshots();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AppProvider>().currentUser;
    if (user == null) {
      return const Scaffold(body: Center(child: Text('Vui lòng đăng nhập')));
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.notifications_active, size: 20),
          SizedBox(width: 8),
          Text('Thông Báo'),
        ]),
        automaticallyImplyLeading: false,
        actions: [
          TextButton(
            onPressed: () => _markAllRead(user.uid),
            child: const Text('Đọc tất cả',
                style: TextStyle(color: Colors.white, fontSize: 13)),
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _buildStream(user.uid),
        builder: (context, snapshot) {
          // Loading lần đầu
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(
                child: CircularProgressIndicator(color: AppColors.primary));
          }

          // Lỗi - hiện hướng dẫn cụ thể
          if (snapshot.hasError) {
            return _ErrorView(error: snapshot.error.toString());
          }

          final rawDocs = snapshot.data?.docs ?? [];

          // ✅ Sort client-side thay vì dùng orderBy
          final docs = List<QueryDocumentSnapshot>.from(rawDocs)
            ..sort((a, b) {
              final ta =
              (a.data() as Map)['createdAt'] as Timestamp?;
              final tb =
              (b.data() as Map)['createdAt'] as Timestamp?;
              if (ta == null && tb == null) return 0;
              if (ta == null) return 1;
              if (tb == null) return -1;
              return tb.compareTo(ta); // newest first
            });

          // Update badge count
          final unread = docs.where((d) {
            return !((d.data() as Map)['isRead'] ?? false);
          }).length;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              context.read<AppProvider>().setNotificationCount(unread);
            }
          });

          if (docs.isEmpty) return _EmptyView();

          // Group theo ngày
          final now = DateTime.now();
          final todayDocs = <QueryDocumentSnapshot>[];
          final olderDocs = <QueryDocumentSnapshot>[];
          for (final doc in docs) {
            final ts = (doc.data() as Map)['createdAt'] as Timestamp?;
            if (ts == null) { olderDocs.add(doc); continue; }
            final dt = ts.toDate();
            if (dt.day == now.day && dt.month == now.month && dt.year == now.year) {
              todayDocs.add(doc);
            } else {
              olderDocs.add(doc);
            }
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (todayDocs.isNotEmpty) ...[
                _Label('Hôm nay'),
                ...todayDocs.map((d) =>
                    _NotifTile(doc: d, onTap: () => _tap(context, d))),
              ],
              if (olderDocs.isNotEmpty) ...[
                _Label('Trước đó'),
                ...olderDocs.map((d) =>
                    _NotifTile(doc: d, onTap: () => _tap(context, d))),
              ],
            ],
          );
        },
      ),
    );
  }

  Future<void> _markAllRead(String uid) async {
    final snap = await FirebaseFirestore.instance
        .collection('notifications')
        .where('targetUid', isEqualTo: uid)
        .where('isRead', isEqualTo: false)
        .get();
    if (snap.docs.isEmpty) return;
    final batch = FirebaseFirestore.instance.batch();
    for (final doc in snap.docs) {
      batch.update(doc.reference, {'isRead': true});
    }
    await batch.commit();
  }

  Future<void> _tap(BuildContext ctx, QueryDocumentSnapshot doc) async {
    final data = doc.data() as Map<String, dynamic>;
    if (!(data['isRead'] ?? false)) {
      doc.reference.update({'isRead': true});
    }
    if (!ctx.mounted) return;
    final sosId = data['sosId'] ?? data['emergencyId'];
    if (sosId == null) return;
    if (data['type'] != 'sos' && data['type'] != 'emergency') return;

    final emergDoc = await FirebaseFirestore.instance
        .collection('emergencies')
        .doc(sosId)
        .get();
    if (!ctx.mounted) return;
    if (!emergDoc.exists) {
      ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(
          content: Text('Tín hiệu đã hết hạn'),
          backgroundColor: AppColors.warning));
      return;
    }
    final e = emergDoc.data()!;
    Navigator.push(ctx, MaterialPageRoute(
      builder: (_) => SosAlertScreen(
        sosId: sosId,
        userName: e['userName'] ?? '',
        userPhone: e['userPhone'] ?? '',
        userEmail: e['userEmail'] ?? '',
        latitude: (e['latitude'] as num?)?.toDouble() ?? 0.0,
        longitude: (e['longitude'] as num?)?.toDouble() ?? 0.0,
      ),
    ));
  }
}

// ==================== SUB-WIDGETS ====================

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8, top: 4),
    child: Text(text,
        style: const TextStyle(
            fontSize: 12, fontWeight: FontWeight.bold,
            color: AppColors.textSecondary, letterSpacing: 1)),
  );
}

class _EmptyView extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Center(
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.notifications_off_outlined,
          size: 80, color: Colors.grey.shade300),
      const SizedBox(height: 16),
      const Text('Chưa có thông báo nào',
          style: TextStyle(color: AppColors.textSecondary,
              fontSize: 16, fontWeight: FontWeight.w500)),
      const SizedBox(height: 8),
      const Text('Khi có người cầu cứu gần bạn,\nthông báo sẽ hiện tại đây',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
          textAlign: TextAlign.center),
    ]),
  );
}

class _ErrorView extends StatelessWidget {
  final String error;
  const _ErrorView({required this.error});
  @override
  Widget build(BuildContext context) {
    final isIndex = error.contains('index') || error.contains('precondition');
    if (isIndex) return _IndexGuide();
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.error_outline, size: 60, color: AppColors.textSecondary),
          const SizedBox(height: 12),
          Text('Lỗi: $error',
              style: const TextStyle(color: AppColors.textSecondary),
              textAlign: TextAlign.center),
        ]),
      ),
    );
  }
}

class _IndexGuide extends StatelessWidget {
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.all(20),
    child: Column(children: [
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.orange.shade50,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.orange.shade200),
        ),
        child: Column(children: [
          const Icon(Icons.warning_amber, color: AppColors.warning, size: 48),
          const SizedBox(height: 12),
          const Text('Cần tạo Composite Index',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
          const SizedBox(height: 8),
          const Text(
            'Firestore yêu cầu tạo Index trước khi truy vấn thông báo.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 20),

          // Step-by-step
          _Step('1', 'Mở Firebase Console',
              'Truy cập: console.firebase.google.com'),
          _Step('2', 'Chọn dự án',
              'model-caldron-489709-m3'),
          _Step('3', 'Vào Firestore Database → Indexes',
              'Chọn tab "Composite"'),
          _Step('4', 'Nhấn "Create Index"',
              'Điền thông tin bên dưới'),

          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF1E1E2E),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('📋 CẤU HÌNH INDEX:',
                    style: TextStyle(color: Colors.white70,
                        fontSize: 11, fontWeight: FontWeight.bold)),
                SizedBox(height: 8),
                Text('Collection ID: notifications',
                    style: TextStyle(color: Colors.greenAccent,
                        fontSize: 12, fontFamily: 'monospace')),
                Text('Field 1: targetUid  →  Ascending (↑)',
                    style: TextStyle(color: Colors.lightBlueAccent,
                        fontSize: 12, fontFamily: 'monospace')),
                Text('Field 2: createdAt  →  Descending (↓)',
                    style: TextStyle(color: Colors.lightBlueAccent,
                        fontSize: 12, fontFamily: 'monospace')),
                Text('Query scope: Collection',
                    style: TextStyle(color: Colors.white60,
                        fontSize: 12, fontFamily: 'monospace')),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Text('⏱️ Index mất khoảng 1-3 phút để build xong',
              style: TextStyle(color: AppColors.textSecondary,
                  fontSize: 12, fontStyle: FontStyle.italic)),
        ]),
      ),
      const SizedBox(height: 16),
      SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: () => (context as Element).markNeedsBuild(),
          icon: const Icon(Icons.refresh),
          label: const Text('Thử lại'),
          style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              padding: const EdgeInsets.symmetric(vertical: 14)),
        ),
      ),
    ]),
  );
}

class _Step extends StatelessWidget {
  final String n, title, desc;
  const _Step(this.n, this.title, this.desc);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        width: 24, height: 24,
        decoration: const BoxDecoration(
            color: AppColors.primary, shape: BoxShape.circle),
        child: Center(child: Text(n,
            style: const TextStyle(color: Colors.white,
                fontSize: 11, fontWeight: FontWeight.bold))),
      ),
      const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(
            fontWeight: FontWeight.w600, fontSize: 13)),
        Text(desc, style: const TextStyle(
            color: AppColors.textSecondary, fontSize: 12)),
      ])),
    ]),
  );
}

class _NotifTile extends StatelessWidget {
  final QueryDocumentSnapshot doc;
  final VoidCallback onTap;
  const _NotifTile({required this.doc, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final data = doc.data() as Map<String, dynamic>;
    final isSos = data['type'] == 'sos' || data['type'] == 'emergency';
    final isRead = data['isRead'] ?? false;
    final ts = data['createdAt'] as Timestamp?;
    String time = '';
    if (ts != null) {
      final dt = ts.toDate();
      time = '${dt.hour.toString().padLeft(2,'0')}:${dt.minute.toString().padLeft(2,'0')} ${dt.day}/${dt.month}';
    }

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isRead ? Colors.white : AppColors.primaryLight.withOpacity(0.4),
          borderRadius: BorderRadius.circular(14),
          border: isSos && !isRead
              ? Border.all(color: AppColors.primary.withOpacity(0.5), width: 1.5)
              : Border.all(color: Colors.grey.shade100),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 6)],
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 46, height: 46,
            decoration: BoxDecoration(
              color: isSos ? AppColors.primary : Colors.blue.shade600,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(isSos ? Icons.warning_amber : Icons.notifications,
                color: Colors.white, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(data['title'] ?? '',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14,
                      color: isRead ? AppColors.textPrimary : AppColors.primary))),
              Text(time, style: const TextStyle(
                  color: AppColors.textSecondary, fontSize: 11)),
            ]),
            const SizedBox(height: 4),
            Text(data['body'] ?? '',
                style: const TextStyle(color: AppColors.textSecondary,
                    fontSize: 13, height: 1.4)),
            if (isSos) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                    color: AppColors.primary, borderRadius: BorderRadius.circular(8)),
                child: const Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.visibility, color: Colors.white, size: 12),
                  SizedBox(width: 4),
                  Text('Xem & hỗ trợ →',
                      style: TextStyle(color: Colors.white,
                          fontSize: 12, fontWeight: FontWeight.w600)),
                ]),
              ),
            ],
          ])),
          if (!isRead)
            Container(
              width: 10, height: 10,
              margin: const EdgeInsets.only(left: 4, top: 2),
              decoration: const BoxDecoration(
                  color: AppColors.primary, shape: BoxShape.circle),
            ),
        ]),
      ),
    );
  }
}