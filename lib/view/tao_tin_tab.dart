// lib/tao_tin_tab.dart
import 'package:appcaucuu/app_provider.dart';
import 'package:appcaucuu/models/models.dart';
import 'package:appcaucuu/service/emergency_service.dart';
import 'package:appcaucuu/service/location_service.dart';
import 'package:appcaucuu/service/relatives_service.dart';
import 'package:appcaucuu/view/relatives_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:appcaucuu/theme/constant.dart';

class TaoTinTab extends StatefulWidget {
  const TaoTinTab({super.key});
  @override
  State<TaoTinTab> createState() => _TaoTinTabState();
}

class _TaoTinTabState extends State<TaoTinTab> {
  final _msgCtrl = TextEditingController();
  EmergencyTarget _target = EmergencyTarget.all;
  List<RelativeModel> _relatives = [];
  List<String> _selectedIds = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadRelatives();
  }

  @override
  void dispose() {
    _msgCtrl.dispose();
    super.dispose();
  }

  void _loadRelatives() {
    final user = context.read<AppProvider>().currentUser;
    if (user == null) return;
    RelativesService.instance.getRelatives(user.uid).listen((list) {
      if (mounted) setState(() => _relatives = list);
    });
  }

  Future<void> _sendCauCuu() async {
    final user = context.read<AppProvider>().currentUser;
    if (user == null) return;

    if (_target == EmergencyTarget.relatives && _selectedIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Vui lòng chọn ít nhất một người thân'),
        backgroundColor: AppColors.warning,
      ));
      return;
    }

    final confirmed = await _showConfirmDialog();
    if (!confirmed) return;

    setState(() => _isLoading = true);
    HapticFeedback.heavyImpact();

    try {
      final position = await LocationService.instance.getCurrentPosition();
      final lat = position?.latitude  ?? user.latitude  ?? 10.7769;
      final lng = position?.longitude ?? user.longitude ?? 106.7009;

      final relativeUserIds = _target == EmergencyTarget.relatives
          ? _relatives.where((r) => _selectedIds.contains(r.id) && r.userId != null).map((r) => r.userId!).toList()
          : null;

      await EmergencyService.instance.sendEmergency(
        user: user,
        latitude: lat,
        longitude: lng,
        message: _msgCtrl.text.isEmpty ? 'Cần giúp đỡ khẩn cấp!' : _msgCtrl.text,
        target: _target,
        targetRelativeIds: relativeUserIds,
      );

      if (mounted) {
        setState(() => _isLoading = false);
        _msgCtrl.clear();
        _showSuccess();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi: $e'), backgroundColor: AppColors.primary),
        );
      }
    }
  }

  Future<bool> _showConfirmDialog() async {
    return await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber, color: AppColors.primary),
            SizedBox(width: 8),
            Text('Xác nhận cầu cứu'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Bạn có chắc muốn gửi tín hiệu cầu cứu?'),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                  color: AppColors.primaryLight, borderRadius: BorderRadius.circular(10)),
              child: Text(
                _target == EmergencyTarget.all
                    ? '📡 Gửi đến TẤT CẢ mọi người trong 5km'
                    : '👨‍👩‍👧 Gửi đến ${_selectedIds.length} người thân đã chọn',
                style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600, fontSize: 13),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
          ElevatedButton.icon(
            onPressed: () => Navigator.pop(context, true),
            icon: const Icon(Icons.send, size: 18),
            label: const Text('Gửi cầu cứu'),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
          ),
        ],
      ),
    ) ?? false;
  }

  void _showSuccess() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 70, height: 70,
              decoration: BoxDecoration(color: AppColors.success.withOpacity(0.1), shape: BoxShape.circle),
              child: const Icon(Icons.check_circle, color: AppColors.success, size: 44),
            ),
            const SizedBox(height: 16),
            const Text('Tín hiệu đã được gửi!',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            const SizedBox(height: 8),
            const Text('Mọi người xung quanh đã được thông báo.\nGiữ bình tĩnh và chờ đợi.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSecondary)),
          ],
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
              child: const Text('Đóng'),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AppProvider>().currentUser;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Tạo Tin Cầu Cứu'),
        automaticallyImplyLeading: false,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ==================== THÔNG TIN (TỰ ĐỘNG) ====================
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.accent.withOpacity(0.2)),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 6)],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    const Icon(Icons.info_outline, color: AppColors.accent, size: 16),
                    const SizedBox(width: 6),
                    const Text('Thông tin của bạn',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.accent)),
                    const Spacer(),
                    Container(
                      width: 8, height: 8,
                      decoration: const BoxDecoration(color: AppColors.success, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 4),
                    const Text('Sẵn sàng', style: TextStyle(color: AppColors.success, fontSize: 11)),
                  ]),
                  const Divider(height: 16),
                  _InfoRow(Icons.person,       'Họ tên',   user?.fullName ?? '---'),
                  _InfoRow(Icons.phone,         'SĐT',      user?.phoneNumber ?? '---'),
                  _InfoRow(Icons.email_outlined, 'Email',   user?.email ?? '---'),
                  _InfoRow(Icons.location_on,   'GPS',
                    user?.latitude != null
                        ? '${user!.latitude!.toStringAsFixed(4)}, ${user.longitude!.toStringAsFixed(4)}'
                        : 'Đang xác định vị trí...',
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // ==================== NỘI DUNG ====================
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 6)],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 14, 16, 0),
                    child: Text('Mô tả tình huống',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.textPrimary)),
                  ),
                  TextField(
                    controller: _msgCtrl,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      hintText: 'Mô tả tình huống bạn đang gặp phải... (không bắt buộc)',
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.all(16),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // ==================== CHỌN ĐỐI TƯỢNG ====================
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 6)],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Gửi cầu cứu đến',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.textPrimary)),
                  const SizedBox(height: 12),

                  _TargetOption(
                    icon: Icons.people,
                    title: 'Tất cả mọi người',
                    subtitle: 'Thông báo đến tất cả trong bán kính 5km',
                    isSelected: _target == EmergencyTarget.all,
                    onTap: () => setState(() => _target = EmergencyTarget.all),
                  ),
                  const SizedBox(height: 8),
                  _TargetOption(
                    icon: Icons.family_restroom,
                    title: 'Chỉ người thân',
                    subtitle: 'Chỉ thông báo đến danh sách người thân đã lưu',
                    isSelected: _target == EmergencyTarget.relatives,
                    onTap: () => setState(() => _target = EmergencyTarget.relatives),
                  ),

                  // RELATIVES LIST
                  if (_target == EmergencyTarget.relatives) ...[
                    const SizedBox(height: 12),
                    const Divider(),
                    const SizedBox(height: 8),

                    if (_relatives.isEmpty)
                      Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.orange.shade50,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Text(
                              'Chưa có người thân. Thêm trong mục Tài Khoản → Danh sách người thân.',
                              style: TextStyle(color: AppColors.warning, fontSize: 13),
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextButton.icon(
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const RelativesScreen()),
                            ),
                            icon: const Icon(Icons.person_add, size: 16),
                            label: const Text('Thêm người thân ngay'),
                          ),
                        ],
                      )
                    else ...[
                      Row(
                        children: [
                          Text('Chọn người thân (${_selectedIds.length}/${_relatives.length})',
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                          const Spacer(),
                          TextButton(
                            onPressed: () => setState(() {
                              if (_selectedIds.length == _relatives.length) {
                                _selectedIds.clear();
                              } else {
                                _selectedIds = _relatives.map((r) => r.id).toList();
                              }
                            }),
                            child: Text(
                              _selectedIds.length == _relatives.length ? 'Bỏ chọn tất cả' : 'Chọn tất cả',
                              style: const TextStyle(color: AppColors.primary, fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                      ..._relatives.map((r) {
                        final isSelected = _selectedIds.contains(r.id);
                        return GestureDetector(
                          onTap: () => setState(() {
                            if (isSelected) _selectedIds.remove(r.id);
                            else _selectedIds.add(r.id);
                          }),
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 6),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: isSelected ? AppColors.primaryLight : Colors.grey.shade50,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isSelected ? AppColors.primary : Colors.grey.shade200,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  isSelected ? Icons.check_circle : Icons.radio_button_unchecked,
                                  color: isSelected ? AppColors.primary : Colors.grey.shade400,
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(r.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                                      Text(r.phoneNumber,
                                          style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                                    ],
                                  ),
                                ),
                                if (r.userId != null)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: AppColors.success.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Text('Có app',
                                        style: TextStyle(color: AppColors.success, fontSize: 10, fontWeight: FontWeight.bold)),
                                  ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ],
                  ],
                ],
              ),
            ),

            const SizedBox(height: 30),

            // ==================== NÚT CẦU CỨU ====================
            // ==================== NÚT CẦU CỨU ====================
            _PulsingSubmitButton(
              isLoading: _isLoading,
              onPressed: _isLoading ? null : _sendCauCuu,
            ),
            const SizedBox(height: 12),
            const Center(
              child: Text('Nhấn để gửi tín hiệu cầu cứu đến mọi người xung quanh',
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
            ),
            const SizedBox(height: 40),
          ],
        ),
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
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(icon, size: 15, color: AppColors.textSecondary),
          const SizedBox(width: 8),
          SizedBox(width: 50, child: Text('$label:', style: const TextStyle(color: AppColors.textSecondary, fontSize: 12))),
          Expanded(child: Text(value,
              style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w500, fontSize: 13),
              overflow: TextOverflow.ellipsis)),
        ],
      ),
    );
  }
}

class _TargetOption extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool isSelected;
  final VoidCallback onTap;

  const _TargetOption({
    required this.icon, required this.title, required this.subtitle,
    required this.isSelected, required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primaryLight : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? AppColors.primary : Colors.grey.shade200,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, color: isSelected ? AppColors.primary : AppColors.textSecondary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: isSelected ? AppColors.primary : AppColors.textPrimary)),
                  Text(subtitle, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                ],
              ),
            ),
            if (isSelected) const Icon(Icons.check_circle, color: AppColors.primary),
          ],
        ),
      ),
    );
  }
}
class _PulsingSubmitButton extends StatefulWidget {
  final bool isLoading;
  final VoidCallback? onPressed;

  const _PulsingSubmitButton({
    Key? key,
    required this.isLoading,
    required this.onPressed,
  }) : super(key: key);

  @override
  State<_PulsingSubmitButton> createState() => _PulsingSubmitButtonState();
}

class _PulsingSubmitButtonState extends State<_PulsingSubmitButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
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
        height: 64, // Chiều cao khớp với nút Cầu Cứu trong TaoTinTab
        decoration: BoxDecoration(
          color: AppColors.primary.withOpacity(opacity.clamp(0.0, 1.0)),
          borderRadius: BorderRadius.circular(16),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 64,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          return Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              // Chỉ hiện gợn sóng khi KHÔNG trong trạng thái loading
              if (!widget.isLoading) ...[
                _buildRipple(
                  1.0 + (_controller.value * 0.3),
                  (1.0 - _controller.value) * 0.5,
                ),
                _buildRipple(
                  1.0 + (((_controller.value + 0.5) % 1.0) * 0.3),
                  (1.0 - ((_controller.value + 0.5) % 1.0)) * 0.5,
                ),
              ],
              // Nút gốc
              SizedBox(
                width: double.infinity,
                height: 64,
                child: ElevatedButton.icon(
                  onPressed: widget.onPressed,
                  icon: widget.isLoading
                      ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2))
                      : const Icon(Icons.emergency, size: 30),
                  label: Text(
                    widget.isLoading ? 'Đang gửi...' : '🚨  CẦU CỨU',
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                    elevation: 8,
                    shadowColor: AppColors.primary.withOpacity(0.5),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}