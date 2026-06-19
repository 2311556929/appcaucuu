// lib/view/sos_active_screen.dart
// SỬA LỖI:
//  1. FIX OVERFLOW: _FullScreenAlertDialog bọc Column trong ConstrainedBox + SingleChildScrollView
//  2. FIX CHAT LOADING: emergency_chats cần Firestore rules (đã thêm trong firestore.rules)
//     + xử lý lỗi StreamBuilder + sắp xếp client-side thay orderBy
//  3. FIX GỌI ĐIỆN: dùng LaunchMode.externalApplication, bỏ canLaunchUrl check
//  4. FIX "TÔI SẼ ĐẾN CỨU": confirmRescue cập nhật 2 bên đã đúng,
//     vấn đề chính là Firestore rules (đã sửa trong firestore.rules)

import 'package:appcaucuu/app_provider.dart';
import 'package:appcaucuu/service/emergency_service.dart';
import 'package:appcaucuu/service/silent_mode_service.dart';
import 'package:appcaucuu/theme/constant.dart';
import 'package:appcaucuu/view/security/rescue_otp_screen.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

// ─────────────────────────────────────────────────────────────────────────────
// SosActiveScreen  (nạn nhân - màn hình đang phát SOS)
// ─────────────────────────────────────────────────────────────────────────────
class SosActiveScreen extends StatefulWidget {
  final String? customMessage;
  const SosActiveScreen({super.key, this.customMessage});

  @override
  State<SosActiveScreen> createState() => _SosActiveScreenState();
}

class _SosActiveScreenState extends State<SosActiveScreen>
    with TickerProviderStateMixin {
  late AnimationController _pulseController;
  late AnimationController _fadeController;
  late Animation<double> _pulseAnim;
  late Animation<double> _fadeAnim;
  bool _isCancelling = false;
  String? _sosId;
  int _elapsedSeconds = 0;

  String? _rescuerName;
  String? _rescuerPhone;
  String? _rescuerUid;
  bool _rescuerConfirmed = false;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 800));
    _fadeController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 500));

    _pulseAnim = Tween<double>(begin: 1.0, end: 1.25).animate(
        CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut));
    _fadeAnim = Tween<double>(begin: 0.0, end: 1.0).animate(_fadeController);

    _pulseController.repeat(reverse: true);
    _fadeController.forward();

    final silentMode = SilentModeService.instance;
    if (!silentMode.isSilentModeActive) {
      HapticFeedback.vibrate();
    }

    _triggerSos();
    _startTimer();
    _listenForRescueNotification();
  }

  void _listenForRescueNotification() {
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      final data = message.data;
      final currentUser = context.read<AppProvider>().currentUser;

      if (data['type'] == 'rescue_otp') {
        if (!mounted) return;
        Navigator.push(context, MaterialPageRoute(
          builder: (_) => RescueOtpScreen(
            sessionId: data['sessionId'],
            currentUserId: currentUser?.uid ?? '',
            role: 'victim',
          ),
        ));
      }
    });
  }

  void _startTimer() {
    Future.delayed(const Duration(seconds: 1), () {
      if (!mounted) return;
      setState(() => _elapsedSeconds++);
      _startTimer();
    });
  }

  Future<void> _triggerSos() async {
    final provider = context.read<AppProvider>();
    _sosId = await provider.triggerSos(message: widget.customMessage);

    if (_sosId != null) {
      EmergencyService.instance.streamEmergency(_sosId!).listen((data) {
        if (data == null || !mounted) return;
        final confirmed = data['rescuerConfirmed'] == true;
        if (confirmed && !_rescuerConfirmed) {
          setState(() {
            _rescuerConfirmed = true;
            _rescuerName = data['rescuerName'];
            _rescuerPhone = data['rescuerPhone'];
            _rescuerUid = data['rescuerUid'];
          });
          _showRescuerComingBanner();
        }
      });
    }
  }

  void _showRescuerComingBanner() {
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (_) => _RescuerComingDialog(
        rescuerName: _rescuerName ?? 'Người cứu hộ',
        rescuerPhone: _rescuerPhone ?? '',
        sosId: _sosId ?? '',
        victimPhone: context.read<AppProvider>().currentUser?.phoneNumber ?? '',
      ),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _fadeController.dispose();
    super.dispose();
  }

  Future<void> _cancelSos() async {
    setState(() => _isCancelling = true);
    await context.read<AppProvider>().cancelSos();
    if (mounted) Navigator.pop(context);
  }

  String get _elapsedTime {
    final m = _elapsedSeconds ~/ 60;
    final s = _elapsedSeconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final isSilent = context.watch<SilentModeService>().isSilentModeActive;

    return WillPopScope(
      onWillPop: () async => false,
      child: Scaffold(
        backgroundColor: AppColors.primaryDark,
        body: SafeArea(
          child: FadeTransition(
            opacity: _fadeAnim,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white24,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.timer,
                                color: Colors.white, size: 16),
                            const SizedBox(width: 6),
                            Text(_elapsedTime,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                      const Spacer(),
                      if (isSilent)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.white12,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: Colors.white30),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.volume_off,
                                  color: Colors.white70, size: 14),
                              SizedBox(width: 4),
                              Text('Im lặng',
                                  style: TextStyle(
                                      color: Colors.white70, fontSize: 12)),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),

                if (_rescuerConfirmed && _rescuerName != null)
                  _RescuerBanner(
                    rescuerName: _rescuerName!,
                    rescuerPhone: _rescuerPhone ?? '',
                    sosId: _sosId ?? '',
                    victimPhone:
                    context.read<AppProvider>().currentUser?.phoneNumber ??
                        '',
                  ),

                const Spacer(),

                AnimatedBuilder(
                  animation: _pulseAnim,
                  builder: (_, child) {
                    return Stack(
                      alignment: Alignment.center,
                      children: [
                        Transform.scale(
                          scale: _pulseAnim.value * 1.5,
                          child: Container(
                            width: 120,
                            height: 120,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withOpacity(0.1),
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
                              color: Colors.white.withOpacity(0.15),
                            ),
                          ),
                        ),
                        Container(
                          width: 120,
                          height: 120,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white,
                          ),
                          child: const Center(
                            child: Text('SOS',
                                style: TextStyle(
                                    color: AppColors.primary,
                                    fontSize: 32,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 3)),
                          ),
                        ),
                      ],
                    );
                  },
                ),

                const SizedBox(height: 40),
                const Text('🚨 Đang cầu cứu mọi người\nxung quanh',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        height: 1.4)),
                const SizedBox(height: 16),
                const Text(
                    'Mọi người trong bán kính 5km đã được\nthông báo và sẽ tới ngay!',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: Colors.white70, fontSize: 16, height: 1.5)),

                const SizedBox(height: 32),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _StatusBadge(
                        icon: Icons.wifi,
                        label: 'Đang phát sóng',
                        color: Colors.greenAccent),
                    const SizedBox(width: 16),
                    _StatusBadge(
                        icon: Icons.location_on,
                        label: 'GPS đã chia sẻ',
                        color: Colors.amberAccent),
                  ],
                ),

                const Spacer(),
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: GestureDetector(
                    onTap: _isCancelling ? null : () => _showCancelDialog(),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                              color: Colors.black.withOpacity(0.2),
                              blurRadius: 8)
                        ],
                      ),
                      child: _isCancelling
                          ? const Center(
                          child: SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                  color: AppColors.primary, strokeWidth: 2)))
                          : const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.cancel_outlined,
                              color: AppColors.primary),
                          SizedBox(width: 8),
                          Text('Hủy Cầu Cứu',
                              style: TextStyle(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16)),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showCancelDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Xác nhận hủy'),
        content: const Text('Bạn muốn hủy tín hiệu cầu cứu này?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Không')),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _cancelSos();
            },
            child: const Text('Hủy cầu cứu'),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Banner: Người đến cứu đã xác nhận
// ─────────────────────────────────────────────────────────────────────────────
class _RescuerBanner extends StatelessWidget {
  final String rescuerName;
  final String rescuerPhone;
  final String sosId;
  final String victimPhone;

  const _RescuerBanner({
    required this.rescuerName,
    required this.rescuerPhone,
    required this.sosId,
    required this.victimPhone,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.green.shade700,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.greenAccent.withOpacity(0.5)),
      ),
      child: Row(
        children: [
          const Icon(Icons.directions_run, color: Colors.white, size: 26),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('✅ Có người đang đến cứu bạn!',
                    style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13)),
                Text(rescuerName,
                    style: const TextStyle(
                        color: Colors.white70, fontSize: 12)),
              ],
            ),
          ),
          GestureDetector(
            onTap: () => _callNumber(rescuerPhone),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(8)),
              child: const Icon(Icons.phone, color: Colors.white, size: 18),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => InAppChatScreen(
                  emergencyId: sosId,
                  myName: 'Tôi (nạn nhân)',
                  myRole: 'victim',
                  otherName: rescuerName,
                  otherPhone: rescuerPhone,
                ),
              ),
            ),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(8)),
              child: const Icon(Icons.chat, color: Colors.white, size: 18),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Dialog: Có người đến cứu
// ─────────────────────────────────────────────────────────────────────────────
class _RescuerComingDialog extends StatelessWidget {
  final String rescuerName;
  final String rescuerPhone;
  final String sosId;
  final String victimPhone;

  const _RescuerComingDialog({
    required this.rescuerName,
    required this.rescuerPhone,
    required this.sosId,
    required this.victimPhone,
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 70,
              height: 70,
              decoration: BoxDecoration(
                color: Colors.green.shade100,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.directions_run,
                  color: Colors.green, size: 40),
            ),
            const SizedBox(height: 16),
            const Text('Có người đang đến cứu bạn!',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(rescuerName,
                style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: AppColors.primary),
                textAlign: TextAlign.center),
            Text('SĐT: $rescuerPhone',
                style: const TextStyle(
                    color: AppColors.textSecondary, fontSize: 14)),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _callNumber(rescuerPhone),
                    icon: const Icon(Icons.phone),
                    label: const Text('Gọi điện'),
                    style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.success),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => InAppChatScreen(
                            emergencyId: sosId,
                            myName: 'Tôi (nạn nhân)',
                            myRole: 'victim',
                            otherName: rescuerName,
                            otherPhone: rescuerPhone,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.chat),
                    label: const Text('Nhắn tin'),
                    style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1565C0)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Đóng'),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// SosAlertScreen  (người nhận - màn hình cảnh báo báo động)
// ─────────────────────────────────────────────────────────────────────────────
class SosAlertScreen extends StatefulWidget {
  final String sosId;
  final String userName;
  final String userPhone;
  final String userEmail;
  final double latitude;
  final double longitude;

  const SosAlertScreen({
    super.key,
    required this.sosId,
    required this.userName,
    required this.userPhone,
    required this.userEmail,
    required this.latitude,
    required this.longitude,
  });

  @override
  State<SosAlertScreen> createState() => _SosAlertScreenState();
}

class _SosAlertScreenState extends State<SosAlertScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _alertController;
  bool _isConfirming = false;
  bool _alreadyConfirmed = false;

  @override
  void initState() {
    super.initState();
    _alertController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 600));
    _alertController.repeat(reverse: true);

    // FIX OVERFLOW: delay để tránh layout chưa ổn định rồi mở dialog
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _showAlertDialog();
    });
  }

  @override
  void dispose() {
    _alertController.dispose();
    super.dispose();
  }

  void _showAlertDialog() {
    if (!mounted) return;
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'dismiss',
      barrierColor: Colors.black.withOpacity(0.7),
      transitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (ctx, anim1, anim2) => _FullScreenAlertDialog(
        userName: widget.userName,
        userPhone: widget.userPhone,
        userEmail: widget.userEmail,
        latitude: widget.latitude,
        longitude: widget.longitude,
        sosId: widget.sosId,
        onConfirmRescue: () {
          Navigator.pop(ctx);
          _handleConfirmRescue();
        },
        onDismiss: () => Navigator.pop(ctx),
      ),
      transitionBuilder: (ctx, anim1, anim2, child) {
        return ScaleTransition(
          scale: Tween<double>(begin: 0.7, end: 1.0).animate(
            CurvedAnimation(parent: anim1, curve: Curves.easeOutBack),
          ),
          child: FadeTransition(opacity: anim1, child: child),
        );
      },
    );
  }

  // FIX XÁC NHẬN 2 BÊN: gọi confirmRescue() cập nhật cả nạn nhân lẫn người cứu
  Future<void> _handleConfirmRescue() async {
    if (_isConfirming || _alreadyConfirmed) return;
    setState(() => _isConfirming = true);

    final currentUser = context.read<AppProvider>().currentUser;
    if (currentUser == null) {
      setState(() => _isConfirming = false);
      return;
    }

    // Lấy victimId từ emergency document
    String? victimId;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('emergencies')
          .doc(widget.sosId)
          .get();
      victimId = doc.data()?['userId'];
    } catch (_) {}

    // Gọi confirmRescue → cập nhật emergency document (người cứu)
    //                    → tạo notification cho nạn nhân (xác nhận 2 bên)
    final ok = await EmergencyService.instance.confirmRescue(
      emergencyId: widget.sosId,
      rescuerUid: currentUser.uid,
      rescuerName: currentUser.fullName,
      rescuerPhone: currentUser.phoneNumber,
      victimUid: victimId,
    );

    if (!mounted) return;
    setState(() {
      _isConfirming = false;
      _alreadyConfirmed = ok;
    });

    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: const Text('✅ Đã xác nhận! Nạn nhân đã được thông báo.'),
        backgroundColor: Colors.green.shade700,
        duration: const Duration(seconds: 3),
      ));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Không thể xác nhận. Vui lòng thử lại.'),
        backgroundColor: Colors.red,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primaryDark,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      const SizedBox(height: 10),
                      AnimatedBuilder(
                        animation: _alertController,
                        builder: (_, __) => Icon(
                          Icons.warning_amber_rounded,
                          color: Color.lerp(Colors.yellow, Colors.orange,
                              _alertController.value),
                          size: 64,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text('🚨 CẦU CỨU KHẨN CẤP',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 2)),
                      const SizedBox(height: 12),
                      const Text(
                          'Có người gặp cầu cứu khẩn cấp\nở gần đây!',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: Colors.white70,
                              fontSize: 16,
                              height: 1.5)),
                      const SizedBox(height: 24),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Thông tin người gặp nạn',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                    color: AppColors.primary)),
                            const Divider(height: 20),
                            _InfoRow(Icons.person, 'Tên', widget.userName),
                            _InfoRow(Icons.phone, 'Điện thoại', widget.userPhone),
                            _InfoRow(Icons.email, 'Email', widget.userEmail),
                            _InfoRow(
                                Icons.location_on,
                                'Vị trí',
                                '${widget.latitude.toStringAsFixed(4)}, '
                                    '${widget.longitude.toStringAsFixed(4)}'),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _ActionButton(
                      icon: Icons.phone,
                      label: 'Gọi điện',
                      color: AppColors.success,
                      onTap: () => _callNumber(widget.userPhone),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _ActionButton(
                      icon: Icons.chat,
                      label: 'Nhắn tin',
                      color: const Color(0xFF1565C0),
                      onTap: () => _openChat(),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _ActionButton(
                      icon: Icons.navigation,
                      label: 'Chỉ đường',
                      color: AppColors.warning,
                      onTap: () => _openMaps(),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton.icon(
                  onPressed: _isConfirming || _alreadyConfirmed
                      ? null
                      : _handleConfirmRescue,
                  icon: _isConfirming
                      ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2))
                      : Icon(
                    _alreadyConfirmed
                        ? Icons.check_circle
                        : Icons.volunteer_activism,
                    color: Colors.white,
                  ),
                  label: Text(
                    _isConfirming
                        ? 'Đang xác nhận...'
                        : _alreadyConfirmed
                        ? '✅ Đã xác nhận đến cứu'
                        : '🦸 Tôi sẽ đến cứu',
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _alreadyConfirmed
                        ? Colors.green.shade700
                        : Colors.redAccent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                    disabledBackgroundColor: Colors.grey.shade600,
                  ),
                ),
              ),

              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Colors.white54),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Đóng',
                      style: TextStyle(color: Colors.white)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openChat() {
    final currentUser = context.read<AppProvider>().currentUser;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => InAppChatScreen(
          emergencyId: widget.sosId,
          myName: currentUser?.fullName ?? 'Người cứu hộ',
          myRole: 'rescuer',
          otherName: widget.userName,
          otherPhone: widget.userPhone,
        ),
      ),
    );
  }

  Future<void> _openMaps() async {
    final uri = Uri.parse(
        'http://maps.google.com/?q=${widget.latitude},${widget.longitude}');
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (await canLaunchUrl(uri)) await launchUrl(uri);
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// FIX OVERFLOW: Full-screen Alert Dialog bọc trong SingleChildScrollView
// ─────────────────────────────────────────────────────────────────────────────
class _FullScreenAlertDialog extends StatefulWidget {
  final String userName;
  final String userPhone;
  final String userEmail;
  final double latitude;
  final double longitude;
  final String sosId;
  final VoidCallback onConfirmRescue;
  final VoidCallback onDismiss;

  const _FullScreenAlertDialog({
    required this.userName,
    required this.userPhone,
    required this.userEmail,
    required this.latitude,
    required this.longitude,
    required this.sosId,
    required this.onConfirmRescue,
    required this.onDismiss,
  });

  @override
  State<_FullScreenAlertDialog> createState() =>
      _FullScreenAlertDialogState();
}

class _FullScreenAlertDialogState extends State<_FullScreenAlertDialog>
    with SingleTickerProviderStateMixin {
  late AnimationController _blinkCtrl;

  @override
  void initState() {
    super.initState();
    _blinkCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 500));
    _blinkCtrl.repeat(reverse: true);
    HapticFeedback.vibrate();
  }

  @override
  void dispose() {
    _blinkCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // FIX OVERFLOW: dùng ConstrainedBox + SingleChildScrollView
    final screenHeight = MediaQuery.of(context).size.height;
    final screenWidth = MediaQuery.of(context).size.width;

    return Align(
      alignment: Alignment.center,
      child: Material(
        color: Colors.transparent,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: screenHeight * 0.78, // Thu nhỏ: trước là 88%
            maxWidth: screenWidth > 420 ? 380 : screenWidth * 0.9,
          ),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 28), // Thu nhỏ: trước là 24, lề rộng hơn để dialog hẹp lại
            decoration: BoxDecoration(
              color: const Color(0xFFCC0000),
              borderRadius: BorderRadius.circular(20), // Thu nhỏ: trước là 24
              boxShadow: [
                BoxShadow(
                    color: Colors.red.withOpacity(0.5), // Thu nhỏ: giảm độ phát sáng
                    blurRadius: 20, // Thu nhỏ: trước là 30
                    spreadRadius: 3) // Thu nhỏ: trước là 5
              ],
            ),
            // FIX: Bọc trong SingleChildScrollView để tránh overflow
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16), // Thu nhỏ: trước là 24
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedBuilder(
                    animation: _blinkCtrl,
                    builder: (_, __) => Icon(
                      Icons.warning_amber_rounded,
                      size: 48, // Thu nhỏ: trước là 72
                      color: Color.lerp(
                          Colors.yellow, Colors.white, _blinkCtrl.value),
                    ),
                  ),
                  const SizedBox(height: 8), // Thu nhỏ: trước là 12
                  const Text('🚨 CẦU CỨU KHẨN CẤP',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 18, // Thu nhỏ: trước là 24
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1)), // Thu nhỏ: trước là 2
                  const SizedBox(height: 6), // Thu nhỏ: trước là 8
                  const Text('Có người gặp cầu cứu khẩn cấp\nở gần đây!',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: Colors.white70, fontSize: 13, height: 1.4)), // Thu nhỏ: trước là 15
                  const SizedBox(height: 14), // Thu nhỏ: trước là 20
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12), // Thu nhỏ: trước là 16
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14), // Thu nhỏ: trước là 16
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Thông tin người gặp nạn',
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13, // Thu nhỏ: trước là 14
                                color: AppColors.primary)),
                        const Divider(height: 12), // Thu nhỏ: trước là 14
                        _InfoRowCompact(
                            Icons.person, 'Tên', widget.userName),
                        _InfoRowCompact(
                            Icons.phone, 'Điện thoại', widget.userPhone),
                        _InfoRowCompact(Icons.email, 'Email', widget.userEmail),
                        _InfoRowCompact(
                            Icons.location_on,
                            'Vị trí',
                            '${widget.latitude.toStringAsFixed(4)}, '
                                '${widget.longitude.toStringAsFixed(4)}'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12), // Thu nhỏ: trước là 16
                  Row(
                    children: [
                      Expanded(
                        child: _CompactActionButton(
                          icon: Icons.phone,
                          label: 'Gọi điện',
                          color: AppColors.success,
                          onTap: () => _callNumber(widget.userPhone),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _CompactActionButton(
                          icon: Icons.chat,
                          label: 'Nhắn tin',
                          color: const Color(0xFF1565C0),
                          onTap: () {
                            widget.onDismiss();
                            Future.delayed(
                                const Duration(milliseconds: 200), () {
                              if (context.mounted) {
                                final currentUser =
                                    context.read<AppProvider>().currentUser;
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => InAppChatScreen(
                                      emergencyId: widget.sosId,
                                      myName: currentUser?.fullName ??
                                          'Người cứu hộ',
                                      myRole: 'rescuer',
                                      otherName: widget.userName,
                                      otherPhone: widget.userPhone,
                                    ),
                                  ),
                                );
                              }
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _CompactActionButton(
                          icon: Icons.navigation,
                          label: 'Chỉ đường',
                          color: AppColors.warning,
                          onTap: () async {
                            final uri = Uri.parse(
                                'http://maps.google.com/?q=${widget.latitude},${widget.longitude}');
                            try {
                              await launchUrl(uri,
                                  mode: LaunchMode.externalApplication);
                            } catch (_) {
                              if (await canLaunchUrl(uri)) await launchUrl(uri);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton.icon(
                      onPressed: widget.onConfirmRescue,
                      icon: const Icon(Icons.volunteer_activism, size: 22),
                      label: const Text('🦸 TÔI SẼ ĐẾN CỨU',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFFCC0000),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: TextButton(
                      onPressed: widget.onDismiss,
                      child: const Text('Đóng thông báo',
                          style: TextStyle(
                              color: Colors.white70, fontSize: 13)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// InAppChatScreen  (nhắn tin in-app giữa nạn nhân và người cứu)
// FIX: Xử lý lỗi StreamBuilder + fix gọi điện + sắp xếp client-side
// ─────────────────────────────────────────────────────────────────────────────
class InAppChatScreen extends StatefulWidget {
  final String emergencyId;
  final String myName;
  final String myRole; // 'victim' | 'rescuer'
  final String otherName;
  final String otherPhone;

  const InAppChatScreen({
    super.key,
    required this.emergencyId,
    required this.myName,
    required this.myRole,
    required this.otherName,
    required this.otherPhone,
  });

  @override
  State<InAppChatScreen> createState() => _InAppChatScreenState();
}

class _InAppChatScreenState extends State<InAppChatScreen> {
  final TextEditingController _msgCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  bool _isSending = false;

  Future<void> _sendMessage() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty) return;
    setState(() => _isSending = true);
    _msgCtrl.clear();

    try {
      await FirebaseFirestore.instance
          .collection('emergency_chats')
          .doc(widget.emergencyId)
          .collection('messages')
          .add({
        'text': text,
        'senderRole': widget.myRole,
        'senderName': widget.myName,
        'createdAt': FieldValue.serverTimestamp(),
      });

      Future.delayed(const Duration(milliseconds: 200), () {
        if (_scrollCtrl.hasClients) {
          _scrollCtrl.animateTo(
            _scrollCtrl.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Không thể gửi tin nhắn: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }

    if (mounted) setState(() => _isSending = false);
  }

  // FIX GỌI ĐIỆN: dùng LaunchMode.externalApplication, bỏ canLaunchUrl blocking
  Future<void> _callOther() async {
    final uri = Uri.parse('tel:${widget.otherPhone}');
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (await canLaunchUrl(uri)) await launchUrl(uri);
    }
  }

  @override
  void dispose() {
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.otherName,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.bold)),
            Text(
              widget.myRole == 'victim'
                  ? 'Người đang đến cứu bạn'
                  : 'Người đang cần cứu hộ',
              style: const TextStyle(color: Colors.white70, fontSize: 11),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _callOther,
            icon: const Icon(Icons.phone, color: Colors.white),
            tooltip: 'Gọi điện',
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: Colors.red.shade50,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                const Icon(Icons.info_outline,
                    color: AppColors.primary, size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '🚨 Nhắn tin khẩn cấp — ID: ${widget.emergencyId.substring(0, widget.emergencyId.length.clamp(0, 8))}...',
                    style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              // FIX: Bỏ orderBy để tránh lỗi index, sắp xếp client-side
              stream: FirebaseFirestore.instance
                  .collection('emergency_chats')
                  .doc(widget.emergencyId)
                  .collection('messages')
                  .snapshots(),
              builder: (context, snapshot) {
                // FIX: Xử lý lỗi thay vì spin mãi
                if (snapshot.hasError) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.error_outline,
                            size: 56, color: AppColors.textSecondary),
                        const SizedBox(height: 12),
                        const Text('Không thể tải tin nhắn',
                            style: TextStyle(
                                color: AppColors.textSecondary, fontSize: 15)),
                        const SizedBox(height: 4),
                        Text(
                          snapshot.error.toString().contains('permission')
                              ? 'Lỗi quyền truy cập Firestore'
                              : 'Lỗi kết nối',
                          style: const TextStyle(
                              color: AppColors.textSecondary, fontSize: 12),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  );
                }

                if (!snapshot.hasData) {
                  return const Center(
                      child: CircularProgressIndicator(
                          color: AppColors.primary));
                }

                // FIX: Sắp xếp client-side thay vì dùng orderBy (tránh cần index)
                final docs = List<QueryDocumentSnapshot>.from(
                    snapshot.data!.docs)
                  ..sort((a, b) {
                    final ta = (a.data() as Map)['createdAt'] as Timestamp?;
                    final tb = (b.data() as Map)['createdAt'] as Timestamp?;
                    if (ta == null && tb == null) return 0;
                    if (ta == null) return 1;
                    if (tb == null) return -1;
                    return ta.compareTo(tb); // oldest first
                  });

                if (docs.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.chat_bubble_outline,
                            size: 60, color: AppColors.textSecondary),
                        const SizedBox(height: 12),
                        const Text('Bắt đầu nhắn tin',
                            style: TextStyle(
                                color: AppColors.textSecondary, fontSize: 15)),
                        const SizedBox(height: 4),
                        Text('Đang chat với ${widget.otherName}',
                            style: const TextStyle(
                                color: AppColors.textSecondary, fontSize: 12)),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  controller: _scrollCtrl,
                  padding: const EdgeInsets.all(16),
                  itemCount: docs.length,
                  itemBuilder: (ctx, i) {
                    final data = docs[i].data() as Map<String, dynamic>;
                    final isMe = data['senderRole'] == widget.myRole;
                    return _ChatBubble(
                      text: data['text'] ?? '',
                      senderName: data['senderName'] ?? '',
                      isMe: isMe,
                      timestamp: data['createdAt'] as Timestamp?,
                    );
                  },
                );
              },
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withOpacity(0.07), blurRadius: 8)
              ],
            ),
            child: Row(
              children: [
                GestureDetector(
                  onTap: _callOther,
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                        color: AppColors.success.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(10)),
                    child: const Icon(Icons.phone,
                        color: AppColors.success, size: 22),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _msgCtrl,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _sendMessage(),
                    decoration: InputDecoration(
                      hintText: 'Nhắn tin...',
                      hintStyle: const TextStyle(
                          color: AppColors.textSecondary, fontSize: 14),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                      filled: true,
                      fillColor: Colors.grey.shade100,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: _isSending ? null : _sendMessage,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(12)),
                    child: _isSending
                        ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2))
                        : const Icon(Icons.send,
                        color: Colors.white, size: 20),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Chat bubble widget
// ─────────────────────────────────────────────────────────────────────────────
class _ChatBubble extends StatelessWidget {
  final String text;
  final String senderName;
  final bool isMe;
  final Timestamp? timestamp;

  const _ChatBubble({
    required this.text,
    required this.senderName,
    required this.isMe,
    this.timestamp,
  });

  @override
  Widget build(BuildContext context) {
    String time = '';
    if (timestamp != null) {
      final dt = timestamp!.toDate();
      time =
      '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Align(
        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
        child: Column(
          crossAxisAlignment:
          isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            if (!isMe)
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 4),
                child: Text(senderName,
                    style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600)),
              ),
            Container(
              constraints: BoxConstraints(
                  maxWidth: MediaQuery.of(context).size.width * 0.72),
              padding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: isMe ? AppColors.primary : Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16),
                  topRight: const Radius.circular(16),
                  bottomLeft: Radius.circular(isMe ? 16 : 4),
                  bottomRight: Radius.circular(isMe ? 4 : 16),
                ),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withOpacity(0.06), blurRadius: 4)
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(text,
                      style: TextStyle(
                          color: isMe ? Colors.white : AppColors.textPrimary,
                          fontSize: 14,
                          height: 1.4)),
                  if (time.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(time,
                        style: TextStyle(
                            fontSize: 10,
                            color: isMe
                                ? Colors.white54
                                : AppColors.textSecondary)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Helper widgets
// ─────────────────────────────────────────────────────────────────────────────
class _StatusBadge extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _StatusBadge(
      {required this.icon, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white12,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 16),
          const SizedBox(width: 6),
          Text(label,
              style: const TextStyle(color: Colors.white, fontSize: 13)),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoRow(this.icon, this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, color: AppColors.primary, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(
                        color: AppColors.textSecondary, fontSize: 12)),
                Text(value,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 14),
                    overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRowCompact extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoRowCompact(this.icon, this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, color: AppColors.primary, size: 16),
          const SizedBox(width: 8),
          SizedBox(
              width: 70,
              child: Text('$label:',
                  style: const TextStyle(
                      color: AppColors.textSecondary, fontSize: 12))),
          Expanded(
            child: Text(value,
                style: const TextStyle(
                    fontWeight: FontWeight.w600, fontSize: 13),
                overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Nút hành động thu nhỏ dùng riêng cho _FullScreenAlertDialog (thông báo nổi)
// Label luôn 1 dòng + ellipsis -> không bao giờ vỡ ký tự xuống dòng dù hẹp
// ─────────────────────────────────────────────────────────────────────────
class _CompactActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _CompactActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 18),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Icon(icon, color: Colors.white, size: 24),
            const SizedBox(height: 4),
            Text(label,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Helper function dùng chung cho gọi điện (tránh lặp code)
// ─────────────────────────────────────────────────────────────────────────────
Future<void> _callNumber(String phone) async {
  final uri = Uri.parse('tel:$phone');
  try {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }
}