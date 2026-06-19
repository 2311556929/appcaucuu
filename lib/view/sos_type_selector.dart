// lib/view/sos_type_selector.dart
// Bottom sheet để chọn loại SOS trước khi kích hoạt
// Thêm tùy chọn "Bắt cóc/Truy đuổi" mới

import 'package:flutter/material.dart';
import 'package:appcaucuu/theme/constant.dart';
import 'sos_active_screen.dart';
import 'kidnap_sos_screen.dart';

/// Hiển thị bottom sheet chọn loại SOS.
/// Gọi từ màn hình chính khi người dùng nhấn nút SOS lần đầu.
void showSosTypeSelector(BuildContext context) {
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => const _SosTypeSelectorSheet(),
  );
}

class _SosTypeSelectorSheet extends StatelessWidget {
  const _SosTypeSelectorSheet();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle bar
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey[300],
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 20),

          const Text(
            'Chọn loại tình huống',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),

          const SizedBox(height: 6),

          const Text(
            'Chọn đúng loại để hệ thống hỗ trợ tốt nhất',
            style: TextStyle(color: Colors.grey, fontSize: 13),
          ),

          const SizedBox(height: 24),

          // Option 1: SOS thông thường
          _SosOption(
            icon: Icons.emergency,
            title: 'Cầu cứu thông thường',
            subtitle: 'Tai nạn, ngã, ốm đột ngột…\nGửi thông báo đến mọi người trong 5km',
            color: AppColors.primary,
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SosActiveScreen()),
              );
            },
          ),

          const SizedBox(height: 12),

          // Option 2: Bắt cóc / Truy đuổi
          _SosOption(
            icon: Icons.shield_outlined,
            title: 'Bắt cóc / Truy đuổi',
            subtitle: 'Đang bị bắt cóc hoặc truy đuổi\n'
                'Bí mật báo người thân + công an • Không rung, không âm thanh\n'
                'Kẻ bắt cóc KHÔNG nhận được thông báo',
            color: const Color(0xFF0D47A1),
            badge: 'BÍ MẬT',
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const KidnapSosScreen()),
              );
            },
          ),

          const SizedBox(height: 16),

          // Nút hủy
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'Hủy',
              style: TextStyle(color: Colors.grey, fontSize: 15),
            ),
          ),
        ],
      ),
    );
  }
}

class _SosOption extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final String? badge;
  final VoidCallback onTap;

  const _SosOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withOpacity(0.05),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withOpacity(0.2)),
        ),
        child: Row(
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: color, size: 26),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: color,
                        ),
                      ),
                      if (badge != null) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: color,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            badge!,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                        color: Colors.black54, fontSize: 12, height: 1.4),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios, color: color.withOpacity(0.5), size: 16),
          ],
        ),
      ),
    );
  }
}
