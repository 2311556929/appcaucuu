// lib/view/security/ekyc_screen.dart
// Màn hình xác thực eKYC - Lớp 1
// Flow: Chụp CCCD → Chụp Selfie → Nộp hồ sơ → Chờ duyệt
// CHẾ ĐỘ: DEMO / PROTOTYPE - SỬ DỤNG MOCK URL TỪ SERVICE

import 'package:flutter/material.dart';
import '../../service/ekyc_service.dart';
import '../../theme/constant.dart';

class EkycScreen extends StatefulWidget {
  final String userId;
  const EkycScreen({super.key, required this.userId});

  @override
  State<EkycScreen> createState() => _EkycScreenState();
}

class _EkycScreenState extends State<EkycScreen> {
  final EkycService _svc = EkycService.instance;

  // Đổi thành kiểu String? để lưu đường dẫn URL ảnh mock từ Service trả về
  String? _cccdUrl;
  String? _selfieUrl;
  bool _loading = false;
  String? _error;

  Future<void> _captureCccd() async {
    setState(() {
      _loading = true;
      _error = null; // Xóa thông báo lỗi cũ nếu có khi chụp lại
    });

    final url = await _svc.captureCccdImage(widget.userId);

    setState(() {
      _cccdUrl = url;
      _loading = false;
      if (url == null) {
        _error = 'Chụp CCCD thất bại. Vui lòng thử lại.';
      }
    });
  }

  Future<void> _captureSelfie() async {
    setState(() {
      _loading = true;
      _error = null; // Xóa thông báo lỗi cũ nếu có khi chụp lại
    });

    final url = await _svc.captureSelfieImage(widget.userId);

    setState(() {
      _selfieUrl = url;
      _loading = false;
      if (url == null) {
        _error = 'Chụp selfie thất bại. Vui lòng thử lại.';
      }
    });
  }

  Future<void> _submit() async {
    if (_cccdUrl == null || _selfieUrl == null) {
      setState(() => _error = 'Vui lòng hoàn thành cả 2 bước xác thực.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    // Truyền trực tiếp chuỗi String URL vào hàm submitKyc
    final success = await _svc.submitKyc(
      userId: widget.userId,
      cccdImageUrl: _cccdUrl!,
      selfieImageUrl: _selfieUrl!,
    );

    if (!mounted) return;
    setState(() => _loading = false);

    if (success) {
      // Nếu thành công thì xóa hoàn toàn lỗi đỏ trên giao diện
      setState(() {
        _error = null;
      });

      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.check_circle, color: Colors.green),
              SizedBox(width: 8),
              Text('Đã nộp hồ sơ'),
            ],
          ),
          content: const Text(
              'Hồ sơ eKYC của bạn đang chờ xét duyệt. Thường mất 1–24 giờ.\n\nSau khi duyệt, bạn có thể dùng tính năng "Anh hùng cứu hộ".'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context); // Đóng Dialog
                Navigator.pop(context); // Quay về màn hình chính Profile/Home
              },
              child: const Text('Đóng'),
            ),
          ],
        ),
      );
    } else {
      setState(() => _error = 'Nộp hồ sơ thất bại. Vui lòng thử lại.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Xác thực danh tính (eKYC)'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Panel giải thích lý do
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.blue.shade200),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Icon(Icons.shield, color: Colors.blue),
                    SizedBox(width: 8),
                    Text('Tại sao cần xác thực?',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                  ]),
                  SizedBox(height: 8),
                  Text(
                    'Để trở thành "Anh hùng" đi cứu người, bạn cần xác thực danh tính thật. '
                        'Điều này giúp đảm bảo an toàn cho nạn nhân và ngăn kẻ xấu giả mạo người cứu hộ.',
                    style: TextStyle(fontSize: 13, color: Colors.black87),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Bước 1: CCCD
            _buildStep(
              step: 1,
              title: 'Chụp ảnh CCCD/CMND',
              subtitle: _cccdUrl != null ? 'Đã nhận ảnh CCCD mẫu thành công' : 'Đặt CCCD dưới ánh sáng tốt, chụp rõ toàn bộ thẻ',
              icon: Icons.credit_card,
              isDone: _cccdUrl != null,
              onTap: _captureCccd,
            ),

            // Preview ảnh CCCD mock sau khi bấm chụp
            if (_cccdUrl != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.network(_cccdUrl!, height: 160, width: double.infinity, fit: BoxFit.cover),
                ),
              ),
            const SizedBox(height: 16),

            // Bước 2: Selfie
            _buildStep(
              step: 2,
              title: 'Chụp ảnh khuôn mặt (Selfie)',
              subtitle: _selfieUrl != null ? 'Đã quét khuôn mặt thành công' : 'Nhìn thẳng vào camera, không đeo khẩu trang',
              icon: Icons.face,
              isDone: _selfieUrl != null,
              onTap: _captureSelfie,
            ),

            // Preview ảnh Selfie mock sau khi bấm chụp
            if (_selfieUrl != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.network(_selfieUrl!, height: 160, width: double.infinity, fit: BoxFit.cover),
                ),
              ),
            const SizedBox(height: 24),

            // Hiển thị thông báo lỗi màu đỏ nếu xảy ra sự cố
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(_error!,
                    style: const TextStyle(color: Colors.red, fontSize: 13, fontWeight: FontWeight.w500)),
              ),

            // Nút nộp hồ sơ lớn
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: (_loading || _cccdUrl == null || _selfieUrl == null)
                    ? null
                    : _submit,
                icon: _loading
                    ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.send),
                label:
                Text(_loading ? 'Đang nộp hồ sơ...' : 'Nộp hồ sơ xác thực'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),

            // Note bảo mật cuối trang
            const SizedBox(height: 16),
            const Row(
              children: [
                Icon(Icons.lock_outline, size: 14, color: Colors.grey),
                SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'Ảnh được mã hóa và chỉ dùng để xác thực danh tính. '
                        'Chúng tôi không chia sẻ thông tin cho bên thứ ba.',
                    style: TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStep({
    required int step,
    required String title,
    required String subtitle,
    required IconData icon,
    required bool isDone,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: _loading ? null : onTap, // Không cho bấm khi đang chạy tải giả lập
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDone ? Colors.green.shade50 : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: isDone ? Colors.green : Colors.grey.shade300, width: 1.5),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.04),
                blurRadius: 6,
                offset: const Offset(0, 2))
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: isDone ? Colors.green : AppColors.primary.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(isDone ? Icons.check : icon,
                  color: isDone ? Colors.white : AppColors.primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Bước $step: $title',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 2),
                  Text(subtitle,
                      style:
                      const TextStyle(fontSize: 12, color: Colors.grey)),
                ],
              ),
            ),
            Icon(
              isDone ? Icons.check_circle : Icons.arrow_forward_ios,
              color: isDone ? Colors.green : Colors.grey,
              size: 18,
            ),
          ],
        ),
      ),
    );
  }
}