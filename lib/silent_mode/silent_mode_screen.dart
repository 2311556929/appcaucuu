// lib/view/silent_mode/silent_mode_screen.dart
// Màn hình cài đặt Silent Mode - người dùng chọn loại màn hình ngụy trang và bật/tắt

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:appcaucuu/service/silent_mode_service.dart';
import 'package:appcaucuu/theme/constant.dart';
import 'decoy_screens.dart';

class SilentModeScreen extends StatefulWidget {
  const SilentModeScreen({super.key});

  @override
  State<SilentModeScreen> createState() => _SilentModeScreenState();
}

class _SilentModeScreenState extends State<SilentModeScreen> {
  @override
  Widget build(BuildContext context) {
    final service = context.watch<SilentModeService>();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Chế độ im lặng'),
        backgroundColor: const Color(0xFF1A1A2E),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Banner cảnh báo
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF1A1A2E), Color(0xFF16213E)],
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.shield_outlined, color: Colors.white, size: 28),
                    SizedBox(width: 10),
                    Text(
                      'Silent Mode',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 10),
                Text(
                  'Khi kích hoạt, app sẽ khóa toàn bộ âm thanh, rung và ẩn màn hình SOS. '
                      'Kẻ ép bạn mở điện thoại chỉ thấy màn hình ngụy trang bình thường. '
                      'Giữ 2 giây góc trên-trái để quay lại app thật.',
                  style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.5),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Toggle bật/tắt
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 8),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: service.isSilentModeActive
                        ? const Color(0xFF1A1A2E).withOpacity(0.1)
                        : Colors.grey[100],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.volume_off,
                    color: service.isSilentModeActive
                        ? const Color(0xFF1A1A2E)
                        : Colors.grey,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Kích hoạt chế độ im lặng',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                          color: Colors.black87,
                        ),
                      ),
                      Text(
                        service.isSilentModeActive
                            ? 'Đang BẬT • App đang ẩn'
                            : 'Đang TẮT • Hoạt động bình thường',
                        style: TextStyle(
                          fontSize: 12,
                          color: service.isSilentModeActive
                              ? const Color(0xFF1A1A2E)
                              : Colors.grey,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: service.isSilentModeActive,
                  onChanged: (_) => service.toggle(),
                  activeColor: const Color(0xFF1A1A2E),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Tiêu đề chọn màn hình ngụy trang
          const Padding(
            padding: EdgeInsets.only(left: 4, bottom: 10),
            child: Text(
              'Chọn màn hình ngụy trang',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
                color: Colors.black87,
              ),
            ),
          ),

          // Danh sách loại màn hình ngụy trang
          ...DecoyScreenType.values.map((type) {
            final isSelected = service.selectedDecoy == type;
            return GestureDetector(
              onTap: () => service.activate(decoy: type),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isSelected
                        ? const Color(0xFF1A1A2E)
                        : Colors.transparent,
                    width: 2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: isSelected
                          ? const Color(0xFF1A1A2E).withOpacity(0.08)
                          : Colors.black.withOpacity(0.04),
                      blurRadius: 8,
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? const Color(0xFF1A1A2E)
                            : Colors.grey[100],
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(type.icon,
                          color: isSelected ? Colors.white : Colors.grey[600]),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        type.label,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                          color: isSelected
                              ? const Color(0xFF1A1A2E)
                              : Colors.black87,
                        ),
                      ),
                    ),
                    if (isSelected)
                      const Icon(Icons.check_circle,
                          color: Color(0xFF1A1A2E), size: 22),
                  ],
                ),
              ),
            );
          }),

          const SizedBox(height: 16),

          // Nút xem thử màn hình ngụy trang
          OutlinedButton.icon(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => DecoyScreenWrapper(type: service.selectedDecoy),
                ),
              );
            },
            icon: const Icon(Icons.preview_outlined),
            label: const Text('Xem thử màn hình ngụy trang'),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),

          const SizedBox(height: 24),

          // Hướng dẫn sử dụng
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.amber[50],
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.amber[200]!),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.info_outline, color: Colors.amber, size: 18),
                    SizedBox(width: 6),
                    Text(
                      'Cách sử dụng',
                      style: TextStyle(
                          fontWeight: FontWeight.bold, color: Colors.black87),
                    ),
                  ],
                ),
                SizedBox(height: 8),
                Text(
                  '1. Bật Silent Mode trước khi rơi vào tình huống nguy hiểm\n'
                      '2. Khi cần kêu cứu, nhấn nút SOS bình thường — app vẫn hoạt động nhưng không phát âm thanh hay rung\n'
                      '3. Nếu bị ép mở điện thoại, người kiểm tra sẽ chỉ thấy màn hình ngụy trang\n'
                      '4. Để quay lại app thật: chạm và giữ 2 giây vào góc trên-trái màn hình ngụy trang',
                  style: TextStyle(fontSize: 13, color: Colors.black87, height: 1.6),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}