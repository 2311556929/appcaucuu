// lib/view/security/rescue_otp_screen.dart
// Màn hình xác thực OTP cứu hộ - Lớp 2
// Hiển thị cho CẢ HAI bên: Nạn nhân & Người cứu hộ
// Nạn nhân thấy OTP để đối chiếu, Người cứu hộ đọc OTP của mình

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../service/rescue_otp_service.dart';
import '../../theme/constant.dart';

class RescueOtpScreen extends StatefulWidget {
  final String sessionId;
  final String currentUserId;
  final String role; // 'victim' | 'rescuer'

  const RescueOtpScreen({
    super.key,
    required this.sessionId,
    required this.currentUserId,
    required this.role,
  });

  @override
  State<RescueOtpScreen> createState() => _RescueOtpScreenState();
}

class _RescueOtpScreenState extends State<RescueOtpScreen> {
  final RescueOtpService _svc = RescueOtpService.instance;
  final TextEditingController _otpController = TextEditingController();
  bool _verifying = false;
  String? _error;

  @override
  void dispose() {
    _otpController.dispose();
    super.dispose();
  }

  Future<void> _verifyOtp() async {
    if (_otpController.text.length != 6) {
      setState(() => _error = 'Mã OTP phải đủ 6 chữ số');
      return;
    }

    setState(() {
      _verifying = true;
      _error = null;
    });

    try {
      // 1. Lấy thông tin session hiện tại từ Firestore để tìm emergencyId
      final sessionSnap = await FirebaseFirestore.instance
          .collection('rescue_sessions')
          .doc(widget.sessionId)
          .get();

      if (!sessionSnap.exists) {
        setState(() => _error = 'Phiên cứu hộ không tồn tại hoặc đã bị hủy.');
        return;
      }

      final emergencyId = sessionSnap.data()?['emergencyId'] as String?;

      // Khai báo tọa độ mặc định phòng trường hợp lỗi
      double victimLat = 0.0;
      double victimLng = 0.0;

      // 2. Nếu tìm thấy emergencyId, truy vấn lấy tọa độ lat/lng của nạn nhân
      if (emergencyId != null && emergencyId.isNotEmpty) {
        final emergencySnap = await FirebaseFirestore.instance
            .collection('emergencies')
            .doc(emergencyId)
            .get();

        if (emergencySnap.exists) {
          victimLat = (emergencySnap.data()?['latitude'] as num?)?.toDouble() ?? 0.0;
          victimLng = (emergencySnap.data()?['longitude'] as num?)?.toDouble() ?? 0.0;
        }
      }

      // 3. GỌI HÀM VERIFY_OTP VỚI ĐẦY ĐỦ THAM SỐ ĐÃ CẬP NHẬT Ở LỚP SERVICE
      final res = await _svc.verifyOtp(
        sessionId: widget.sessionId,
        otpCode: _otpController.text,
        currentUserId: widget.currentUserId,
        role: widget.role,
        victimLat: victimLat,
        victimLng: victimLng,
      );

      if (!mounted) return;

      if (!res.success) {
        setState(() => _error = res.message);
      }
      // Nếu thành công, giao diện sẽ tự chuyển đổi nhờ StreamBuilder lắng nghe status == 'confirmed'
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Đã xảy ra lỗi hệ thống: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _verifying = false);
      }
    }
  }
  @override
  Widget build(BuildContext context) {
    final isVictim = widget.role == 'victim';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Xác thực người cứu hộ'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        automaticallyImplyLeading: false, // Không cho back khi đang cứu hộ
      ),
      body: StreamBuilder<RescueSession?>(
        stream: _svc.watchSession(widget.sessionId),
        builder: (context, snapshot) {
          final session = snapshot.data;

          // Nếu session đã confirmed (bên kia xác nhận trước)
          if (session?.status == RescueSessionStatus.confirmed) {
            return _buildConfirmedView();
          }

          if (session?.status == RescueSessionStatus.expired) {
            return _buildExpiredView();
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const SizedBox(height: 16),

                // Icon bảo vệ
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.handshake,
                    size: 40,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 20),

                Text(
                  isVictim ? 'Xác nhận người cứu hộ' : 'Mã OTP của bạn',
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  isVictim
                      ? 'Yêu cầu người cứu hộ đọc mã OTP rồi nhập vào đây để xác nhận danh tính.'
                      : 'Đọc mã này cho nạn nhân nghe khi gặp mặt để xác nhận bạn là người cứu hộ thật.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.grey, fontSize: 13),
                ),
                const SizedBox(height: 28),

                // Hiển thị OTP của người cứu hộ (để họ đọc cho nạn nhân)
                if (!isVictim && session != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 32, vertical: 20),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.orange.shade300, width: 2),
                    ),
                    child: Column(
                      children: [
                        const Text('Mã OTP của bạn',
                            style: TextStyle(
                                color: Colors.orange,
                                fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        Text(
                          session.otpCode,
                          style: const TextStyle(
                            fontSize: 42,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 8,
                            color: Colors.deepOrange,
                          ),
                        ),
                        const SizedBox(height: 8),
                        GestureDetector(
                          onTap: () {
                            Clipboard.setData(
                                ClipboardData(text: session.otpCode));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Đã sao chép mã OTP')),
                            );
                          },
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.copy, size: 14, color: Colors.grey),
                              SizedBox(width: 4),
                              Text('Sao chép',
                                  style: TextStyle(
                                      color: Colors.grey, fontSize: 12)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    '⏱ Mã có hiệu lực 10 phút',
                    style: TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                ],

                // Nạn nhân nhập OTP
                if (isVictim) ...[
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.warning_amber, color: Colors.red),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Nếu người đến không có mã OTP, đây có thể là kẻ giả mạo! Hãy từ chối tiếp cận và gọi 113.',
                            style: TextStyle(
                                color: Colors.red,
                                fontSize: 12,
                                fontWeight: FontWeight.w500),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _otpController,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 28,
                        letterSpacing: 8,
                        fontWeight: FontWeight.bold),
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      hintText: '000000',
                      hintStyle: TextStyle(
                          color: Colors.grey.shade300, letterSpacing: 8),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                            color: AppColors.primary, width: 2),
                      ),
                      counterText: '',
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    Text(_error!,
                        style: const TextStyle(
                            color: Colors.red, fontSize: 13),
                        textAlign: TextAlign.center),
                  ],
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _verifying ? null : _verifyOtp,
                      icon: _verifying
                          ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.verified_user),
                      label: Text(
                          _verifying ? 'Đang xác thực...' : 'Xác nhận OTP'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildConfirmedView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.check_circle, color: Colors.green, size: 80),
            const SizedBox(height: 16),
            const Text('Xác thực thành công!',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            const Text('Ca cứu hộ đã bắt đầu. Hệ thống đang theo dõi lộ trình.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey)),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white),
              child: const Text('Tiếp tục'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExpiredView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.timer_off, color: Colors.orange, size: 80),
            const SizedBox(height: 16),
            const Text('Mã OTP đã hết hạn',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            const Text('Mã OTP chỉ có hiệu lực 10 phút. Vui lòng tạo lại phiên cứu hộ.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey)),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, false),
              style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange,
                  foregroundColor: Colors.white),
              child: const Text('Quay lại'),
            ),
          ],
        ),
      ),
    );
  }
}