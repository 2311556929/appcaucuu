import 'package:appcaucuu/theme/constant.dart';
import 'package:appcaucuu/view/sos_active_screen.dart';
import 'package:appcaucuu/view/co_quan_screen.dart';
import 'package:appcaucuu/app_provider.dart';
import 'package:appcaucuu/view/nearby_agencies_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

// FIX: Xóa import trùng 'package:flutter/material.dart' (có 2 lần)

class TrangChuTab extends StatelessWidget {
  const TrangChuTab({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AppProvider>(
      builder: (context, provider, _) {
        final user = provider.currentUser;

        return Scaffold(
          backgroundColor: AppColors.background,
          body: CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 140,
                floating: false,
                pinned: true,
                backgroundColor: AppColors.primary,
                automaticallyImplyLeading: false,
                flexibleSpace: FlexibleSpaceBar(
                  background: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [AppColors.primary, AppColors.primaryDark],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Text(
                                  'Xin chào 👋',
                                  style: TextStyle(
                                      color: Colors.white70, fontSize: 14),
                                ),
                                Text(
                                  // FIX: user?.fullName thay vì user?.name (nhất quán)
                                  user?.fullName ?? 'Người dùng',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                            Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border:
                                Border.all(color: Colors.white, width: 2),
                              ),
                              child: CircleAvatar(
                                radius: 24,
                                backgroundColor: Colors.white30,
                                child: Text(
                                  user?.initials ?? 'U',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Status
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          color: AppColors.success.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                              color: AppColors.success.withOpacity(0.3)),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: const BoxDecoration(
                                color: AppColors.success,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 10),
                            const Text(
                              'Đang hoạt động - Sẵn sàng hỗ trợ',
                              style: TextStyle(
                                color: AppColors.success,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      const Text(
                        'Cơ quan khẩn cấp',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 12),

                      _AgencyCard(
                        icon: Icons.local_police,
                        title: 'Cơ Quan Công An',
                        subtitle: 'Tìm công an gần nhất • 113',
                        color: AppColors.policeBlue,
                        onTap: () => _openAgency(context, 'police'),
                      ),
                      const SizedBox(height: 10),
                      _AgencyCard(
                        icon: Icons.local_fire_department,
                        title: 'Phòng Cháy Chữa Cháy',
                        subtitle: 'Tìm PCCC gần nhất • 114',
                        color: AppColors.fireOrange,
                        onTap: () => _openAgency(context, 'fire'),
                      ),
                      const SizedBox(height: 10),
                      _AgencyCard(
                        icon: Icons.local_hospital,
                        title: 'Cơ Sở Y Tế',
                        subtitle: 'Tìm bệnh viện gần nhất • 115',
                        color: AppColors.medicalGreen,
                        onTap: () => _openAgency(context, 'medical'),
                      ),

                      const SizedBox(height: 24),

                      const Text(
                        'Gọi khẩn cấp nhanh',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          _QuickCallButton(
                              number: '113',
                              label: 'Công An',
                              icon: Icons.local_police,
                              color: AppColors.policeBlue),
                          const SizedBox(width: 8),
                          _QuickCallButton(
                              number: '114',
                              label: 'Cứu Hỏa',
                              icon: Icons.local_fire_department,
                              color: AppColors.fireOrange),
                          const SizedBox(width: 8),
                          _QuickCallButton(
                              number: '115',
                              label: 'Cấp Cứu',
                              icon: Icons.local_hospital,
                              color: AppColors.medicalGreen),
                        ],
                      ),

                      const SizedBox(height: 24),

                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Colors.blue.shade200),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.info_outline,
                                color: AppColors.accent, size: 20),
                            SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Nhấn nút CẦU CỨU bên dưới để gửi tín hiệu khẩn cấp đến mọi người trong bán kính 5km.',
                                style: TextStyle(
                                    color: AppColors.accent, fontSize: 13),
                              ),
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

          // Thay thế phần floatingActionButton cũ bằng dòng này:
          floatingActionButton: const _PulsingEmergencyButton(),
          floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,

        );
      },
    );
  }

  void _openAgency(BuildContext context, String type) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => NearbyAgenciesScreen(agencyType: type)),
    );
  }
}

class _AgencyCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _AgencyCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: color.withOpacity(0.1),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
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
                    Text(title,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: AppColors.textPrimary)),
                    const SizedBox(height: 2),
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

class _QuickCallButton extends StatelessWidget {
  final String number;
  final String label;
  final IconData icon;
  final Color color;

  const _QuickCallButton({
    required this.number,
    required this.label,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: () => _makeCall(context),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color.withOpacity(0.3)),
          ),
          child: Column(
            children: [
              Icon(icon, color: color, size: 24),
              const SizedBox(height: 4),
              Text(number,
                  style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.bold,
                      fontSize: 16)),
              Text(label,
                  style:
                  TextStyle(color: color.withOpacity(0.8), fontSize: 11)),
            ],
          ),
        ),
      ),
    );
  }

  void _makeCall(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape:
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Gọi khẩn cấp'),
        content: Text('Gọi $number - $label?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Hủy')),
          ElevatedButton.icon(
            onPressed: () async {
              Navigator.pop(context);
              final uri = Uri(scheme: 'tel', path: number);
              if (await canLaunchUrl(uri)) await launchUrl(uri);
            },
            icon: const Icon(Icons.phone, size: 18),
            label: const Text('Gọi ngay'),
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary),
          ),
        ],
      ),
    );
  }
}
class _PulsingEmergencyButton extends StatefulWidget {
  const _PulsingEmergencyButton({Key? key}) : super(key: key);

  @override
  State<_PulsingEmergencyButton> createState() => _PulsingEmergencyButtonState();
}

class _PulsingEmergencyButtonState extends State<_PulsingEmergencyButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    // Khởi tạo animation chạy liên tục trong 1.5 giây
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _buildRipple(double scale, double opacity) {
    return Transform.scale(
      scale: scale,
      child: Container(
        width: double.infinity,
        height: 56, // Chiều cao tương đương với FAB
        decoration: BoxDecoration(
          color: AppColors.primary.withOpacity(opacity.clamp(0.0, 1.0)),
          borderRadius: BorderRadius.circular(16),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 32),
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          return Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              // Vòng lan tỏa 1 (to hơn, mờ hơn)
              _buildRipple(
                1.0 + (_controller.value * 0.4),
                (1.0 - _controller.value) * 0.5,
              ),
              // Vòng lan tỏa 2 (nhỏ hơn, rõ hơn, chạy trễ một nhịp)
              _buildRipple(
                1.0 + (((_controller.value + 0.5) % 1.0) * 0.4),
                (1.0 - ((_controller.value + 0.5) % 1.0)) * 0.5,
              ),
              // Nút chính
              child!,
            ],
          );
        },
        child: FloatingActionButton.extended(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const SosActiveScreen()),
          ),
          backgroundColor: AppColors.primary,
          heroTag: 'emergency_fab',
          elevation: 8,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          label: const Text(
            '🚨 CẦU CỨU KHẨN CẤP',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
            ),
          ),
        ),
      ),
    );
  }
}