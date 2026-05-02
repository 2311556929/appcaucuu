import 'package:appcaucuu/models/models.dart';
import 'package:appcaucuu/service/emergency_service.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:appcaucuu/theme/constant.dart';


class EmergencyDetailScreen extends StatelessWidget {
  final String emergencyId;
  final NotificationModel? notification;

  const EmergencyDetailScreen({
    super.key,
    required this.emergencyId,
    this.notification,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Chi Tiết Cầu Cứu'),
        backgroundColor: AppColors.primary,
      ),
      body: FutureBuilder<EmergencyModel?>(
        future: EmergencyService.instance.getEmergency(emergencyId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data == null) {
            return const Center(child: Text('Không tìm thấy thông tin'));
          }

          final emergency = snapshot.data!;
          return _buildContent(context, emergency);
        },
      ),
    );
  }

  Widget _buildContent(BuildContext context, EmergencyModel emergency) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Alert header
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.primary, AppColors.primaryDark],
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Column(
              children: [
                Icon(Icons.emergency, color: Colors.white, size: 50),
                SizedBox(height: 8),
                Text(
                  '🚨 CẦU CỨU KHẨN CẤP',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Người dưới đây cần giúp đỡ khẩn cấp!',
                  style: TextStyle(color: Colors.white70, fontSize: 14),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // User info card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 8,
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Thông tin người cầu cứu',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: AppColors.textPrimary,
                  ),
                ),
                const Divider(),
                _InfoRow(
                    icon: Icons.person, label: 'Họ tên', value: emergency.userName),
                _InfoRow(
                    icon: Icons.phone,
                    label: 'Điện thoại',
                    value: emergency.userPhone),
                _InfoRow(
                    icon: Icons.email, label: 'Email', value: emergency.userEmail),
                _InfoRow(
                    icon: Icons.message,
                    label: 'Nội dung',
                    value: emergency.message),
                _InfoRow(
                  icon: Icons.access_time,
                  label: 'Thời gian',
                  value:
                  '${emergency.createdAt.hour}:${emergency.createdAt.minute.toString().padLeft(2, '0')} - ${emergency.createdAt.day}/${emergency.createdAt.month}/${emergency.createdAt.year}',
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Action buttons
          Row(
            children: [
              Expanded(
                child: _ActionButton(
                  icon: Icons.phone,
                  label: 'Gọi điện',
                  color: AppColors.success,
                  onTap: () => _makeCall(emergency.userPhone),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ActionButton(
                  icon: Icons.message,
                  label: 'Nhắn tin',
                  color: AppColors.accent,
                  onTap: () => _sendSms(emergency.userPhone),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // GPS button
          SizedBox(
            width: double.infinity,
            child: _ActionButton(
              icon: Icons.navigation,
              label: '📍 Chỉ đường đến người gặp nạn (GPS)',
              color: AppColors.primary,
              onTap: () =>
                  _openGps(emergency.latitude, emergency.longitude),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _makeCall(String phone) async {
    final uri = Uri(scheme: 'tel', path: phone);
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  Future<void> _sendSms(String phone) async {
    final uri = Uri(scheme: 'sms', path: phone);
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  Future<void> _openGps(double lat, double lng) async {
    final uri = Uri.parse(
        'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng&travelmode=driving');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppColors.textSecondary),
          const SizedBox(width: 10),
          SizedBox(
            width: 80,
            child: Text(
              '$label:',
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ),
        ],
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
    return ElevatedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 20),
      label: Text(label),
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
    );
  }
}