// lib/view/home_screen.dart
// FIX: agencyType dùng 'hospital' (khớp với NearbyAgenciesScreen)
// FIX: Dùng Material InkWell cho agency cards để không bị thoát
// NEW: Voice Trigger SOS - kích hoạt bằng giọng nói
import 'package:appcaucuu/app_provider.dart';
import 'package:appcaucuu/silent_mode/decoy_screens.dart';
import 'package:appcaucuu/theme/constant.dart';
import 'package:appcaucuu/view/nearby_agencies_screen.dart';
import 'package:appcaucuu/view/sos_active_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:appcaucuu/view/sos_type_selector.dart';
import 'package:appcaucuu/service/silent_mode_service.dart';
import 'package:appcaucuu/service/voice_sos_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final VoiceSosService _voiceService = VoiceSosService.instance;

  @override
  void initState() {
    super.initState();
    // Đăng ký callback kích hoạt SOS bằng giọng nói
    _voiceService.onSosTriggered = () {
      if (mounted) {
        _showSosConfirm(context, triggeredByVoice: true);
      }
    };
    // Khởi tạo dịch vụ nhận dạng giọng nói
    _voiceService.initialize();
  }

  @override
  void dispose() {
    _voiceService.onSosTriggered = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final user = provider.currentUser;
    final isSilentMode = context.watch<SilentModeService>().isSilentModeActive;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppColors.primary, AppColors.primaryDark],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 46, height: 46,
                    decoration: const BoxDecoration(
                        color: Colors.white24, shape: BoxShape.circle),
                    child: Center(
                      child: Text(
                        user?.initials ?? '?',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Xin chào 👋',
                            style: TextStyle(
                                color: Colors.white70, fontSize: 13)),
                        Text(
                          user?.fullName ?? 'Người dùng',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => provider.refreshLocation(),
                    icon: const Icon(Icons.my_location,
                        color: Colors.white, size: 22),
                  ),
                ],
              ),
            ),

            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [

                    // ── VOICE SOS BANNER ──
                    _VoiceSosBanner(
                      voiceService: _voiceService,
                      onToggle: (enabled) => _voiceService.setEnabled(enabled),
                    ),
                    const SizedBox(height: 16),

                    const Text(
                      'Cơ quan hỗ trợ gần đây',
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary),
                    ),
                    const SizedBox(height: 12),

                    // FIX: Dùng type 'police','fire','hospital' (khớp NearbyAgenciesScreen)
                    _AgencyCard(
                      icon: Icons.local_police,
                      title: 'Cơ quan Công an',
                      subtitle: 'Tìm công an gần nhất • Gọi: 113',
                      color: const Color(0xFF1565C0),
                      bgColor: const Color(0xFFE3F2FD),
                      agencyType: 'police', // FIX
                    ),
                    const SizedBox(height: 12),
                    _AgencyCard(
                      icon: Icons.local_fire_department,
                      title: 'Phòng cháy chữa cháy',
                      subtitle: 'Tìm PCCC gần nhất • Gọi: 114',
                      color: const Color(0xFFE65100),
                      bgColor: const Color(0xFFFFF3E0),
                      agencyType: 'fire', // FIX
                    ),
                    const SizedBox(height: 12),
                    _AgencyCard(
                      icon: Icons.local_hospital,
                      title: 'Cơ sở Y tế',
                      subtitle: 'Tìm bệnh viện gần nhất • Gọi: 115',
                      color: const Color(0xFF2E7D32),
                      bgColor: const Color(0xFFE8F5E9),
                      agencyType: 'hospital', // FIX: không phải 'medical'
                    ),

                    const SizedBox(height: 24),

                    // Quick dial
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.primaryLight),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(children: [
                            Icon(Icons.phone, color: AppColors.primary, size: 18),
                            SizedBox(width: 8),
                            Text('Gọi khẩn cấp nhanh',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.textPrimary)),
                          ]),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _EmergencyNum(label: 'Công An', number: '113',
                                  color: AppColors.policeBlue),
                              _EmergencyNum(label: 'Cứu Hỏa', number: '114',
                                  color: AppColors.fireOrange),
                              _EmergencyNum(label: 'Cấp Cứu', number: '115',
                                  color: AppColors.medicalGreen),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 100),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      // FIX: Vẫn hiện nút SOS khi silent mode bật — nhưng khi nhấn sẽ gửi ngầm + chuyển sang màn hình ngụy trang
      // (không ẩn nút vì người dùng cần nhấn để gửi SOS bí mật)
      floatingActionButton: _SosButton(
        onPressed: () => _showSosConfirm(context),
        isSilentMode: isSilentMode,
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }

  void _showSosConfirm(BuildContext context, {bool triggeredByVoice = false}) {
    final silentService = context.read<SilentModeService>();
    final isSilent = silentService.isSilentModeActive;

    if (isSilent) {
      context.read<AppProvider>().triggerSos(message: "CẦU CỨU ẨN DANH (SILENT MODE ACTIVE)");
      final decoyType = silentService.selectedDecoy;
      Navigator.push(
        context,
        PageRouteBuilder(
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
          pageBuilder: (_, __, ___) => DecoyScreenWrapper(type: decoyType),
        ),
      );
      return;
    }

    // Nếu kích hoạt bằng giọng nói → hiện banner xác nhận trước khi gửi
    if (triggeredByVoice) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Row(children: [
            Icon(Icons.mic, color: Colors.white),
            SizedBox(width: 8),
            Expanded(child: Text('🎤 Phát hiện lệnh SOS bằng giọng nói!',
                style: TextStyle(fontWeight: FontWeight.bold))),
          ]),
          backgroundColor: AppColors.primary,
          duration: const Duration(seconds: 2),
        ),
      );
    }

    showSosTypeSelector(context);
  }
}

// FIX: Tách agencyType ra field riêng, dùng Navigator trực tiếp
class _AgencyCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final Color bgColor;
  final String agencyType;

  const _AgencyCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.bgColor,
    required this.agencyType,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      elevation: 2,
      shadowColor: Colors.black12,
      child: InkWell(
        // FIX: Dùng InkWell thay GestureDetector để không bị conflict
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (ctx) =>
                  NearbyAgenciesScreen(agencyType: agencyType),
            ),
          );
        },
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 54, height: 54,
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: color, size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 15)),
                    const SizedBox(height: 4),
                    Text(subtitle,
                        style: const TextStyle(
                            color: AppColors.textSecondary, fontSize: 12)),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: color),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmergencyNum extends StatelessWidget {
  final String label;
  final String number;
  final Color color;

  const _EmergencyNum(
      {required this.label, required this.number, required this.color});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () async {
        final uri = Uri(scheme: 'tel', path: number);
        // Luôn thử mở app điện thoại, kể cả khi canLaunchUrl trả về false
        // (một số thiết bị Android block canLaunchUrl với tel: scheme)
        try {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        } catch (_) {
          // Fallback: thử lại với platform default
          if (await canLaunchUrl(uri)) {
            await launchUrl(uri);
          }
        }
      },
      child: Column(
        children: [
          Container(
            padding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(number,
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 18)),
          ),
          const SizedBox(height: 4),
          Text(label,
              style: const TextStyle(
                  fontSize: 12, color: AppColors.textSecondary)),
        ],
      ),
    );
  }
}

class _SosButton extends StatefulWidget {
  final VoidCallback onPressed;
  final bool isSilentMode;
  const _SosButton({required this.onPressed, this.isSilentMode = false});
  @override
  State<_SosButton> createState() => _SosButtonState();
}

class _SosButtonState extends State<_SosButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(seconds: 1));
    _anim = Tween<double>(begin: 1.0, end: 1.15).animate(
        CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));
    _ctrl.repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (_, child) =>
          Transform.scale(scale: _anim.value, child: child),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 90, height: 90,
            decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.isSilentMode
                    ? const Color(0xFF1A1A2E).withOpacity(0.2)
                    : AppColors.primary.withOpacity(0.2)),
          ),
          GestureDetector(
            onTap: widget.onPressed,
            child: Container(
              width: 74, height: 74,
              decoration: BoxDecoration(
                gradient: widget.isSilentMode
                    ? const RadialGradient(
                    colors: [Color(0xFF263238), Color(0xFF1A1A2E)])
                    : const RadialGradient(
                    colors: [Color(0xFFEF5350), AppColors.primaryDark]),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: widget.isSilentMode
                        ? const Color(0xFF1A1A2E).withOpacity(0.5)
                        : AppColors.primary.withOpacity(0.5),
                    blurRadius: 16,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('SOS',
                        style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 22,
                            letterSpacing: 2)),
                    if (widget.isSilentMode)
                      const Icon(Icons.volume_off, color: Colors.white70, size: 12),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── VOICE SOS BANNER ──────────────────────────────────────────────────────
class _VoiceSosBanner extends StatelessWidget {
  final VoiceSosService voiceService;
  final ValueChanged<bool> onToggle;

  const _VoiceSosBanner({
    required this.voiceService,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: voiceService,
      builder: (context, _) {
        final isEnabled = voiceService.isEnabled;
        final isListening = voiceService.isListening;
        final isAvailable = voiceService.isAvailable;

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: isEnabled
                ? (isListening
                ? AppColors.primary.withOpacity(0.12)
                : AppColors.primaryLight)
                : Colors.grey.shade100,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isEnabled ? AppColors.primary : Colors.grey.shade300,
              width: 1.2,
            ),
          ),
          child: Row(
            children: [
              // Mic icon với animation khi đang nghe
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                width: 40, height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isEnabled
                      ? (isListening
                      ? AppColors.primary
                      : AppColors.primary.withOpacity(0.15))
                      : Colors.grey.shade300,
                ),
                child: Icon(
                  isListening ? Icons.mic : Icons.mic_none,
                  color: isEnabled ? AppColors.primary : Colors.grey,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'SOS bằng giọng nói',
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: AppColors.textPrimary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isEnabled
                          ? (isListening
                          ? '🎤 Đang lắng nghe... Nói "Cứu tôi" để kích hoạt'
                          : voiceService.statusText)
                          : isAvailable
                          ? 'Nói "Cứu tôi" hoặc "Help" để gửi SOS'
                          : 'Thiết bị không hỗ trợ nhận dạng giọng nói',
                      style: TextStyle(
                          fontSize: 11,
                          color: isEnabled
                              ? AppColors.primary
                              : AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              // Toggle switch
              Switch(
                value: isEnabled,
                activeColor: AppColors.primary,
                onChanged: isAvailable ? onToggle : null,
              ),
            ],
          ),
        );
      },
    );
  }
}
