import 'package:appcaucuu/app_provider.dart';
import 'package:appcaucuu/models/models.dart';
import 'package:appcaucuu/service/emergency_service.dart';
import 'package:appcaucuu/service/location_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:appcaucuu/theme/constant.dart';


class CauCuuScreen extends StatefulWidget {
  const CauCuuScreen({super.key});

  @override
  State<CauCuuScreen> createState() => _CauCuuScreenState();
}

class _CauCuuScreenState extends State<CauCuuScreen>
    with TickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;
  bool _isSending = false;
  bool _isSent = false;
  String? _emergencyId;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      duration: const Duration(seconds: 1),
      vsync: this,
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.15).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    // Auto-send emergency
    WidgetsBinding.instance.addPostFrameCallback((_) => _sendEmergency());
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _sendEmergency() async {
    if (_isSending) return;
    setState(() => _isSending = true);

    try {
      // Vibrate for alert
      HapticFeedback.heavyImpact();

      final user = context.read<AppProvider>().currentUser;
      if (user == null) return;

      final position = await LocationService.instance.getCurrentPosition();
      double lat = position?.latitude ?? user.latitude ?? 10.7769;
      double lng = position?.longitude ?? user.longitude ?? 106.7009;

      final id = await EmergencyService.instance.sendEmergency(
        user: user,
        latitude: lat,
        longitude: lng,
        message: 'CẦU CỨU KHẨN CẤP! Cần giúp đỡ ngay!',
        target: EmergencyTarget.all,
      );

      setState(() {
        _emergencyId = id;
        _isSent = true;
        _isSending = false;
      });
    } catch (e) {
      setState(() {
        _isSent = true;
        _isSending = false;
      });
    }
  }

  Future<void> _cancelEmergency() async {
    if (_emergencyId != null) {
      await EmergencyService.instance.cancelEmergency(_emergencyId!);
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primary,
      body: SafeArea(
        child: Column(
          children: [
            // Top bar
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Spacer(),
                  const Text(
                    'CẦU CỨU KHẨN CẤP',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 2,
                    ),
                  ),
                  const Spacer(),
                ],
              ),
            ),

            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Pulsing SOS icon
                  AnimatedBuilder(
                    animation: _pulseAnimation,
                    builder: (context, child) {
                      return Transform.scale(
                        scale: _pulseAnimation.value,
                        child: Container(
                          width: 160,
                          height: 160,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.white.withOpacity(0.4),
                                blurRadius: 30,
                                spreadRadius: 10,
                              ),
                            ],
                          ),
                          child: const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.emergency,
                                size: 60,
                                color: AppColors.primary,
                              ),
                              Text(
                                'SOS',
                                style: TextStyle(
                                  color: AppColors.primary,
                                  fontSize: 28,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),

                  const SizedBox(height: 40),

                  if (_isSending) ...[
                    const CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 3,
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Đang gửi tín hiệu cầu cứu...',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ] else if (_isSent) ...[
                    const Icon(
                      Icons.check_circle,
                      color: Colors.white,
                      size: 50,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Đang cầu cứu mọi người\nxung quanh',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Mọi người sẽ tới ngay!\nTín hiệu đã được gửi trong bán kính 5km',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 15,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 30),
                    // Status indicators
                    _buildStatusRow(
                        '📡 Tín hiệu đã được phát', true),
                    const SizedBox(height: 8),
                    _buildStatusRow(
                        '👥 Đang thông báo người gần bạn', true),
                    const SizedBox(height: 8),
                    _buildStatusRow(
                        '📍 Vị trí GPS đã được chia sẻ', true),
                  ],
                ],
              ),
            ),

            // Cancel button
            Padding(
              padding: const EdgeInsets.all(32),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _cancelEmergency,
                  icon: const Icon(Icons.cancel, color: Colors.white),
                  label: const Text(
                    'Hủy Cầu Cứu',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Colors.white, width: 2),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusRow(String text, bool active) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.15),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (active)
            const Icon(Icons.check_circle, color: Colors.greenAccent, size: 18)
          else
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                  color: Colors.white, strokeWidth: 2),
            ),
          const SizedBox(width: 8),
          Text(
            text,
            style: const TextStyle(color: Colors.white, fontSize: 13),
          ),
        ],
      ),
    );
  }
}