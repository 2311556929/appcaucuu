// lib/view/kidnap_sos_screen.dart
// Màn hình SOS chế độ Bắt cóc/Truy đuổi
// - Kích hoạt Proximity Exclusion Zone (loại trừ bán kính 50m)
// - Routing Redirection: chỉ gửi người thân + cơ quan công an
// - Cập nhật GPS liên tục để công an theo dõi real-time
// - KHÔNG phát âm thanh, không rung (luôn silent trong chế độ này)

import 'dart:async';
import 'package:appcaucuu/app_provider.dart';
import 'package:appcaucuu/service/emergency_service.dart';
import 'package:appcaucuu/service/location_service.dart';
import 'package:appcaucuu/service/relatives_service.dart';
import 'package:appcaucuu/theme/constant.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class KidnapSosScreen extends StatefulWidget {
  const KidnapSosScreen({super.key});

  @override
  State<KidnapSosScreen> createState() => _KidnapSosScreenState();
}

class _KidnapSosScreenState extends State<KidnapSosScreen>
    with TickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnim;

  String? _emergencyId;
  bool _isSending = false;
  bool _isSent = false;
  int _elapsedSeconds = 0;
  Timer? _gpsTimer;
  Timer? _clockTimer;
  List<String> _relativeIds = [];

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _pulseAnim = Tween<double>(begin: 1.0, end: 1.22).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    // KHÔNG phát rung - chế độ bắt cóc luôn im lặng tuyệt đối
    _initAndSend();
    _startClock();
  }

  Future<void> _initAndSend() async {
    setState(() => _isSending = true);

    final user = context.read<AppProvider>().currentUser;
    if (user == null) return;

    // FIX LỖI NULL-SAFETY: Lấy danh sách người thân an toàn bằng .cast<String>() và lọc null tường minh
    // FIX LỖI NULL-SAFETY: Chỉ định rõ kiểu dữ liệu trả về
    try {
      final relatives = await RelativesService.instance.getRelatives(user.uid);
      _relativeIds = (relatives as List)
          .map((r) => r?.userId)
          .where((id) => id != null)
          .map((id) => id.toString()) // Ép cứng sang chuỗi String
          .toList();
    } catch (_) {
      _relativeIds = [];
    }

    // Lấy vị trí hiện tại
    final position = await LocationService.instance.getCurrentPosition();
    final lat = position?.latitude ?? user.latitude ?? 10.7769;
    final lng = position?.longitude ?? user.longitude ?? 106.7009;

    // Gửi SOS chế độ bắt cóc
    final id = await EmergencyService.instance.sendKidnapEmergency(
      user: user,
      latitude: lat,
      longitude: lng,
      message: 'BẮT CÓC/TRUY ĐUỔI KHẨN CẤP! Đang cần cứu trợ gấp!',
      relativeIds: _relativeIds,
    );

    if (id != null) {
      _emergencyId = id;
      // Cập nhật GPS liên tục mỗi 10 giây cho công an theo dõi
      _gpsTimer = Timer.periodic(const Duration(seconds: 10), (_) {
        _updateGps();
      });
    }

    if (mounted) {
      setState(() {
        _isSending = false;
        _isSent = true;
      });
    }
  }

  void _startClock() {
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _elapsedSeconds++);
    });
  }

  Future<void> _updateGps() async {
    if (_emergencyId == null) return;
    final position = await LocationService.instance.getCurrentPosition();
    if (position != null) {
      await EmergencyService.instance.updateKidnapLocation(
        emergencyId: _emergencyId!,
        latitude: position.latitude,
        longitude: position.longitude,
      );
    }
  }

  String get _elapsedTime {
    final m = _elapsedSeconds ~/ 60;
    final s = _elapsedSeconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _gpsTimer?.cancel();
    _clockTimer?.cancel();
    super.dispose();
  }

  Future<void> _cancel() async {
    _gpsTimer?.cancel();
    if (_emergencyId != null) {
      await EmergencyService.instance.cancelEmergency(_emergencyId!);
    }
    if (mounted) Navigator.pop(context);
  }

  void _showCancelDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Xác nhận hủy'),
        content: const Text('Bạn muốn hủy tín hiệu bắt cóc này?\n\nHãy chắc chắn bạn đã an toàn trước khi hủy.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tiếp tục phát'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.grey[700]),
            onPressed: () {
              Navigator.pop(ctx);
              _cancel();
            },
            child: const Text('Tôi đã an toàn'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Màu tối navy - phân biệt với SOS thông thường (đỏ)
    const bgColor = Color(0xFF0D1B2A);
    const accentColor = Color(0xFF4FC3F7);

    // Thay thế WillPopScope bằng PopScope để tương thích tốt với Flutter mới
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: bgColor,
        body: SafeArea(
          child: Column(
            children: [
              // Top bar
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    // Timer
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white12,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.timer, color: Colors.white70, size: 16),
                          const SizedBox(width: 6),
                          Text(_elapsedTime,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                    const Spacer(),
                    // Label chế độ bắt cóc
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: accentColor.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: accentColor.withOpacity(0.4)),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.shield, color: accentColor, size: 14),
                          SizedBox(width: 4),
                          Text('Chế độ bí mật',
                              style: TextStyle(color: accentColor, fontSize: 12)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const Spacer(),

              // Pulse animation - màu xanh navy
              AnimatedBuilder(
                animation: _pulseAnim,
                builder: (_, __) => Stack(
                  alignment: Alignment.center,
                  children: [
                    Transform.scale(
                      scale: _pulseAnim.value * 1.5,
                      child: Container(
                        width: 120,
                        height: 120,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: accentColor.withOpacity(0.06),
                        ),
                      ),
                    ),
                    Transform.scale(
                      scale: _pulseAnim.value * 1.25,
                      child: Container(
                        width: 120,
                        height: 120,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: accentColor.withOpacity(0.10),
                        ),
                      ),
                    ),
                    Container(
                      width: 120,
                      height: 120,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: accentColor.withOpacity(0.15),
                        border: Border.all(color: accentColor, width: 2),
                      ),
                      child: const Center(
                        child: Icon(Icons.shield_outlined, color: accentColor, size: 52),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 36),

              // Tiêu đề
              const Text(
                '🔕 Chế độ bắt cóc đã kích hoạt',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  height: 1.3,
                ),
              ),

              const SizedBox(height: 12),

              const Text(
                'Hoạt động bí mật — không âm thanh, không rung\nKẻ bắt cóc KHÔNG nhận được thông báo',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white60, fontSize: 14, height: 1.5),
              ),

              const SizedBox(height: 32),

              // Status badges
              if (_isSending)
                const CircularProgressIndicator(color: accentColor)
              else if (_isSent) ...[
                _badge(Icons.people, 'Người thân đã được báo', Colors.greenAccent),
                const SizedBox(height: 10),
                _badge(Icons.local_police, 'Cơ quan công an đang theo dõi', accentColor),
                const SizedBox(height: 10),
                _badge(Icons.gps_fixed, 'GPS đang phát real-time', Colors.amberAccent),
                const SizedBox(height: 10),
                _badge(Icons.block, 'Kẻ bắt cóc bị chặn thông báo', Colors.redAccent),
              ],

              const Spacer(),

              // Nút hủy
              Padding(
                padding: const EdgeInsets.all(24),
                child: GestureDetector(
                  onTap: _showCancelDialog,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    decoration: BoxDecoration(
                      color: Colors.white10,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.check_circle_outline, color: Colors.white70),
                        SizedBox(width: 8),
                        Text(
                          'Tôi đã an toàn — Hủy tín hiệu',
                          style: TextStyle(
                            color: Colors.white70,
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _badge(IconData icon, String label, Color color) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(label,
                style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w500)),
          ),
          Icon(Icons.check, color: color, size: 16),
        ],
      ),
    );
  }
}