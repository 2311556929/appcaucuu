// lib/view/account_screen.dart
import 'package:appcaucuu/app_provider.dart';
import 'package:appcaucuu/service/auth_service.dart';
import 'package:appcaucuu/service/silent_mode_service.dart';
import 'package:appcaucuu/silent_mode/silent_mode_screen.dart';
import 'package:appcaucuu/theme/constant.dart';
import 'package:appcaucuu/view/auth/login_screen.dart';
import 'package:appcaucuu/view/diary_screen.dart';
import 'package:appcaucuu/view/relatives_screen.dart';
import 'package:appcaucuu/view/reward_screen.dart'; // Đã kết nối sang màn hình thưởng
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final user = provider.currentUser;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Tài khoản'),
        automaticallyImplyLeading: false,
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              const SizedBox(height: 24),

              // Avatar
              Container(
                width: 88, height: 88,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFFE91E8C), AppColors.primary],
                    begin: Alignment.topLeft, end: Alignment.bottomRight,
                  ),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    user?.initials ?? '?',
                    style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              const SizedBox(height: 14),

              Text(user?.fullName ?? 'Người dùng',
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
              const SizedBox(height: 4),
              Text(user?.email ?? '',
                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
              const SizedBox(height: 4),
              if (user?.phoneNumber != null && user!.phoneNumber.isNotEmpty)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.phone, size: 14, color: AppColors.textSecondary),
                    const SizedBox(width: 4),
                    Text(user.phoneNumber,
                        style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                  ],
                ),

              const SizedBox(height: 28),

              // ==================== LIÊN KẾT & KHEN THƯỞNG ====================
              _SectionCard(
                title: 'Liên kết',
                items: [
                  _MenuItem(
                    icon: Icons.family_restroom,
                    label: 'Danh sách người thân',
                    subtitle: 'Quản lý số điện thoại người thân',
                    color: AppColors.accent,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const RelativesScreen()),
                    ),
                  ),
                  // Thêm mục Hệ thống Khen thưởng tại đây
                  _MenuItem(
                    icon: Icons.emoji_events_outlined,
                    label: 'Hệ thống Khen thưởng',
                    subtitle: 'Xem huy hiệu & Bảng xếp hạng Anh hùng',
                    color: const Color(0xFFFFB300), // Màu vàng cam vinh danh
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const RewardScreen()),
                    ),
                  ),
                  // Thêm mục Nhật ký cá nhân tại đây
                  _MenuItem(
                    icon: Icons.book_outlined,
                    label: 'Nhật ký của tôi',
                    subtitle: 'Ghi lại cảm xúc và những điều muốn nhớ',
                    color: const Color(0xFF8E24AA),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const DiaryScreen()),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // ==================== BẢO MẬT NÂNG CAO ====================
              _SectionCard(
                title: 'Bảo mật nâng cao',
                items: [
                  _MenuItem(
                    icon: Icons.volume_off,
                    label: 'Chế độ im lặng',
                    subtitle: context.watch<SilentModeService>().isSilentModeActive
                        ? '🟢 Đang BẬT — App đang ẩn'
                        : 'Ẩn SOS khi bị ép kiểm tra điện thoại',
                    color: const Color(0xFF1A1A2E),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const SilentModeScreen()),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // ==================== THÔNG TIN TÀI KHOẢN ====================
              _SectionCard(
                title: 'Tài khoản',
                items: [
                  _MenuItem(
                    icon: Icons.person_outline,
                    label: 'Thông tin cá nhân',
                    subtitle: 'Chỉnh sửa họ tên, SĐT',
                    color: AppColors.textPrimary,
                    onTap: () => _showEditProfileDialog(context, user),
                  ),
                  _MenuItem(
                    icon: Icons.lock_outline,
                    label: 'Đổi mật khẩu',
                    subtitle: 'Gửi email đặt lại mật khẩu',
                    color: AppColors.textPrimary,
                    onTap: () => _resetPassword(context, user?.email ?? ''),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // ==================== HỖ TRỢ ====================
              _SectionCard(
                title: 'Hỗ trợ',
                items: [
                  _MenuItem(
                    icon: Icons.menu_book_outlined,
                    label: 'Hướng dẫn sử dụng',
                    subtitle: 'Cách dùng các tính năng',
                    color: AppColors.textPrimary,
                    onTap: () => _showGuide(context),
                  ),
                  _MenuItem(
                    icon: Icons.info_outline,
                    label: 'Điều khoản & Chính sách',
                    subtitle: 'Bảo mật và quyền riêng tư',
                    color: AppColors.textPrimary,
                    onTap: () => _showTerms(context),
                  ),
                  _MenuItem(
                    icon: Icons.star_outline,
                    label: 'Đánh giá ứng dụng',
                    subtitle: 'Để lại phản hồi của bạn',
                    color: AppColors.textPrimary,
                    onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Cảm ơn sự ủng hộ của bạn! ⭐'), backgroundColor: AppColors.success),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Logout
              GestureDetector(
                onTap: () => _confirmLogout(context),
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 8)],
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.logout, color: AppColors.primary, size: 22),
                      SizedBox(width: 14),
                      Text('Đăng xuất',
                          style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600, fontSize: 15)),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 12),
              const Text('Phiên bản 1.0.0',
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
              const SizedBox(height: 100),
            ],
          ),
        ),
      ),
    );
  }

  void _confirmLogout(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Đăng xuất'),
        content: const Text('Bạn có chắc muốn đăng xuất không?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () async {
              Navigator.pop(ctx);
              await context.read<AppProvider>().logout();
              if (context.mounted) {
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                      (r) => false,
                );
              }
            },
            child: const Text('Đăng xuất'),
          ),
        ],
      ),
    );
  }

  void _showEditProfileDialog(BuildContext context, user) {
    if (user == null) return;
    final nameCtrl  = TextEditingController(text: user.fullName);
    final phoneCtrl = TextEditingController(text: user.phoneNumber);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        padding: EdgeInsets.only(
          left: 24, right: 24, top: 24,
          bottom: MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(child: Container(width: 40, height: 4,
                decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 20),
            const Text('Chỉnh sửa thông tin', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 20),
            TextFormField(controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Họ và tên', prefixIcon: Icon(Icons.person_outline))),
            const SizedBox(height: 14),
            TextFormField(controller: phoneCtrl, keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Số điện thoại', prefixIcon: Icon(Icons.phone_outlined))),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity, height: 52,
              child: ElevatedButton(
                onPressed: () async {
                  try {
                    await FirebaseFirestore.instance.collection('users').doc(user.uid).update({
                      'fullName': nameCtrl.text.trim(),
                      'phoneNumber': phoneCtrl.text.trim(),
                    });
                    await AuthService().updateProfile(user.uid, {
                      'fullName': nameCtrl.text.trim(),
                      'phoneNumber': phoneCtrl.text.trim(),
                    });
                    if (context.mounted) {
                      Navigator.pop(context);
                      await context.read<AppProvider>().loadUserData(user.uid);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Đã cập nhật thông tin!'), backgroundColor: AppColors.success),
                      );
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Lỗi: $e'), backgroundColor: AppColors.primary),
                      );
                    }
                  }
                },
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                child: const Text('Lưu thay đổi', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _resetPassword(BuildContext context, String email) async {
    if (email.isEmpty) return;
    try {
      await AuthService().resetPassword(email);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Email đặt lại mật khẩu đã gửi đến $email'),
              backgroundColor: AppColors.success),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi: $e'), backgroundColor: AppColors.primary),
        );
      }
    }
  }

  void _showGuide(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => DraggableScrollableSheet(
        expand: false, initialChildSize: 0.7,
        builder: (_, ctrl) => SingleChildScrollView(
          controller: ctrl,
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(child: Container(width: 40, height: 4,
                  decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)))),
              const SizedBox(height: 20),
              const Text('Hướng dẫn sử dụng', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 20),
              _GuideItem('1', '🚨 Nút SOS khẩn cấp', 'Nhấn nút SOS đỏ để phát tín hiệu đến mọi người trong 5km.'),
              _GuideItem('2', '📝 Tạo tin cầu cứu', 'Vào "Tạo Tin", mô tả tình huống, chọn đối tượng nhận thông báo.'),
              _GuideItem('3', '🤖 AI trợ lý', 'Hỏi AI về xử lý khẩn cấp, ra lệnh bằng giọng nói để AI gọi giúp bạn.'),
              _GuideItem('4', '👨‍👩‍👧 Người thân', 'Thêm danh sách người thân để gửi cầu cứu riêng đến họ.'),
              _GuideItem('5', '🏥 Cơ quan gần nhất', 'Xem bản đồ và gọi điện cho công an, PCCC, bệnh viện gần nhất.'),
              _GuideItem('6', '📖 Nhật ký', 'Ghi lại cảm xúc hằng ngày trong mục Tài khoản → Nhật ký của tôi.'),
              _GuideItem('7', '🥷 Chế độ im lặng', 'Khi bật, mở app sẽ thấy màn hình ngụy trang. Giữ 2 giây góc trên-trái để quay lại app thật.'),
            ],
          ),
        ),
      ),
    );
  }

  void _showTerms(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Điều khoản & Chính sách'),
        content: const SingleChildScrollView(
          child: Text(
            'AppCauCuu được phát triển với mục đích hỗ trợ người dùng trong các tình huống khẩn cấp.\n\n'
                '• Dữ liệu vị trí chỉ được chia sẻ khi bạn kích hoạt tính năng cầu cứu.\n\n'
                '• Thông tin cá nhân được bảo mật theo chính sách Firebase.\n\n'
                '• App không chịu trách nhiệm về độ chính xác của thông tin từ bên thứ ba.\n\n'
                '• Sử dụng có trách nhiệm, không lạm dụng tính năng cầu cứu.',
            style: TextStyle(height: 1.6),
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Đã hiểu'),
          ),
        ],
      ),
    );
  }
}

// ==================== WIDGETS TĨNH (GIỮ NGUYÊN) ====================
class _SectionCard extends StatelessWidget {
  final String title;
  final List<_MenuItem> items;
  const _SectionCard({required this.title, required this.items});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
          child: Text(title, style: const TextStyle(
            fontSize: 12, fontWeight: FontWeight.bold,
            color: AppColors.textSecondary, letterSpacing: 1,
          )),
        ),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 8)],
          ),
          child: Column(
            children: items.asMap().entries.map((e) {
              final isLast = e.key == items.length - 1;
              return Column(
                children: [
                  e.value,
                  if (!isLast) const Divider(height: 1, indent: 52, endIndent: 16),
                ],
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}

class _MenuItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _MenuItem({
    required this.icon, required this.label, required this.subtitle,
    required this.color, required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: Container(
        width: 36, height: 36,
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: color, size: 20),
      ),
      title: Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
      trailing: const Icon(Icons.chevron_right, color: AppColors.textSecondary, size: 20),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    );
  }
}

class _GuideItem extends StatelessWidget {
  final String number, title, description;
  const _GuideItem(this.number, this.title, this.description);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28, height: 28,
            decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
            child: Center(child: Text(number, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13))),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text(description, style: const TextStyle(color: AppColors.textSecondary, height: 1.5)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}