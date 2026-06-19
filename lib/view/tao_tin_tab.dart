// lib/view/tao_tin_tab.dart
// UPGRADED:
//  - Gửi đến: cho phép chọn NHIỀU đối tượng cùng lúc (multi-select)
//  - Cơ quan chức năng: mở rộng 3 sub-checkbox: Công an 113, Cứu hỏa 114, Cấp cứu 115
//  - AI nhận dạng nhiều tình huống khẩn cấp

import 'package:appcaucuu/app_provider.dart';
import 'package:appcaucuu/models/models.dart';
import 'package:appcaucuu/service/emergency_service.dart';
import 'package:appcaucuu/service/location_service.dart';
import 'package:appcaucuu/service/relatives_service.dart';
import 'package:appcaucuu/view/kidnap_sos_screen.dart';
import 'package:appcaucuu/view/relatives_screen.dart';
import 'package:appcaucuu/view/sos_active_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:appcaucuu/theme/constant.dart';

// ======================== ENUM: Loại tình huống ========================
enum SituationType {
  kidnap,
  lost,
  assault,
  heartAttack,
  accident,
  drowning,
  fire,
  poisoning,
  fall,
}

// ======================== METADATA tình huống ========================
class _SituationMeta {
  final String label;
  final String emoji;
  final Color color;
  final IconData icon;
  final String aiHint;
  final String defaultMessage;
  final bool secretMode;

  const _SituationMeta({
    required this.label,
    required this.emoji,
    required this.color,
    required this.icon,
    required this.aiHint,
    required this.defaultMessage,
    this.secretMode = false,
  });
}

const Map<SituationType, _SituationMeta> _situationMeta = {
  SituationType.kidnap: _SituationMeta(
    label: 'Bắt cóc',
    emoji: '🔒',
    color: Color(0xFF0D47A1),
    icon: Icons.shield,
    aiHint: '🤖 AI phát hiện: Tình huống BẮT CÓC\n'
        '• Chỉ gửi đến người thân + Công an\n'
        '• Kẻ bắt cóc KHÔNG nhận được thông báo',
    defaultMessage: 'BẮT CÓC/TRUY ĐUỔI KHẨN CẤP!',
    secretMode: true,
  ),
  SituationType.lost: _SituationMeta(
    label: 'Đi lạc',
    emoji: '🗺️',
    color: Color(0xFF00796B),
    icon: Icons.location_off,
    aiHint: '🤖 AI phát hiện: ĐI LẠC\n'
        '• Gửi vị trí GPS đến người thân',
    defaultMessage: 'Tôi bị đi lạc, không biết đường về!',
  ),
  SituationType.assault: _SituationMeta(
    label: 'Bị đánh',
    emoji: '🥊',
    color: Color(0xFFB71C1C),
    icon: Icons.personal_injury,
    aiHint: '🤖 AI phát hiện: BỊ TẤN CÔNG\n'
        '• Gửi ngay đến người thân + Công an 113',
    defaultMessage: 'Tôi đang bị tấn công, cần giúp đỡ khẩn cấp!',
  ),
  SituationType.heartAttack: _SituationMeta(
    label: 'Đau tim',
    emoji: '❤️',
    color: Color(0xFFE53935),
    icon: Icons.favorite_border,
    aiHint: '🤖 AI phát hiện: ĐAU TIM / Y TẾ KHẨN CẤP\n'
        '• Thông báo người thân + Gọi cấp cứu 115',
    defaultMessage: 'Tôi đang đau ngực / khó thở, cần cấp cứu ngay!',
  ),
  SituationType.accident: _SituationMeta(
    label: 'Tai nạn',
    emoji: '🚗',
    color: Color(0xFFF57F17),
    icon: Icons.car_crash,
    aiHint: '🤖 AI phát hiện: TAI NẠN GIAO THÔNG\n'
        '• Chia sẻ vị trí đến người thân & cơ quan cứu hộ',
    defaultMessage: 'Tôi bị tai nạn giao thông, cần giúp đỡ!',
  ),
  SituationType.drowning: _SituationMeta(
    label: 'Đuối nước',
    emoji: '🌊',
    color: Color(0xFF0277BD),
    icon: Icons.water,
    aiHint: '🤖 AI phát hiện: ĐUỐI NƯỚC\n'
        '• Gửi khẩn cấp đến người thân + lực lượng cứu hộ',
    defaultMessage: 'Có người đang bị đuối nước, cần cứu hộ khẩn cấp!',
  ),
  SituationType.fire: _SituationMeta(
    label: 'Hỏa hoạn',
    emoji: '🔥',
    color: Color(0xFFDD2C00),
    icon: Icons.local_fire_department,
    aiHint: '🤖 AI phát hiện: HỎA HOẠN / CHÁY\n'
        '• Gửi ngay đến người thân và cơ quan PCCC 114',
    defaultMessage: 'Đang xảy ra cháy, cần lực lượng chữa cháy khẩn cấp!',
  ),
  SituationType.poisoning: _SituationMeta(
    label: 'Ngộ độc',
    emoji: '☠️',
    color: Color(0xFF558B2F),
    icon: Icons.sick,
    aiHint: '🤖 AI phát hiện: NGỘ ĐỘC\n'
        '• Gọi cấp cứu 115 để được hướng dẫn sơ cứu ngay',
    defaultMessage: 'Tôi/người thân bị ngộ độc, cần cấp cứu ngay!',
  ),
  SituationType.fall: _SituationMeta(
    label: 'Té ngã',
    emoji: '🤕',
    color: Color(0xFF6A1B9A),
    icon: Icons.airline_seat_flat_angled,
    aiHint: '🤖 AI phát hiện: TÉ NGÃ / CHẤN THƯƠNG\n'
        '• Gửi vị trí và thông báo đến người thân ngay',
    defaultMessage: 'Tôi bị té ngã nặng, không thể đứng dậy, cần giúp đỡ!',
  ),
};

const Map<SituationType, List<String>> _situationKeywords = {
  SituationType.kidnap: [
    'bắt cóc', 'bat coc', 'bị bắt', 'bi bat',
    'truy đuổi', 'truy duoi', 'bị bắt giữ', 'bi bat giu',
    'bắt giữ', 'bat giu', 'bị ép', 'bi ep',
    'bị cưỡng', 'bi cuong', 'hijack', 'kidnap', 'abduct',
  ],
  SituationType.lost: [
    'đi lạc', 'di lac', 'bị lạc', 'bi lac',
    'không biết đường', 'khong biet duong',
    'lạc đường', 'lac duong', 'lost', 'mất tích', 'mat tich',
  ],
  SituationType.assault: [
    'bị đánh', 'bi danh', 'bị tấn công', 'bi tan cong',
    'đang đánh tôi', 'dang danh toi', 'bị hành hung', 'bi hanh hung',
    'tấn công', 'tan cong', 'assault', 'attacked',
  ],
  SituationType.heartAttack: [
    'đau tim', 'dau tim', 'đau ngực', 'dau nguc',
    'khó thở', 'kho tho', 'ngừng tim', 'ngung tim',
    'heart attack', 'cardiac', 'đột quỵ', 'dot quy', 'stroke',
  ],
  SituationType.accident: [
    'tai nạn', 'tai nan', 'xe đâm', 'xe dam',
    'va chạm', 'va cham', 'accident', 'crash',
    'tai nạn giao thông', 'tai nan giao thong',
  ],
  SituationType.drowning: [
    'đuối nước', 'duoi nuoc', 'chết đuối', 'chet duoi',
    'drowning', 'drowned', 'rơi xuống nước', 'roi xuong nuoc',
  ],
  SituationType.fire: [
    'cháy', 'chay', 'lửa', 'lua', 'hỏa hoạn', 'hoa hoan',
    'đám cháy', 'dam chay', 'fire', 'burning',
  ],
  SituationType.poisoning: [
    'ngộ độc', 'ngo doc', 'bị ngộ độc', 'bi ngo doc',
    'poisoned', 'poison', 'ngộ độc thực phẩm',
  ],
  SituationType.fall: [
    'té ngã', 'te nga', 'ngã', 'nga',
    'bị ngã', 'bi nga', 'fall', 'fell', 'gãy xương', 'gay xuong',
  ],
};

class _QuickChip {
  final SituationType type;
  final String text;
  const _QuickChip(this.type, this.text);
}

const List<_QuickChip> _quickChips = [
  _QuickChip(SituationType.kidnap,     '🔒 Bắt cóc'),
  _QuickChip(SituationType.assault,    '🥊 Bị đánh'),
  _QuickChip(SituationType.heartAttack,'❤️ Đau tim'),
  _QuickChip(SituationType.accident,   '🚗 Tai nạn'),
  _QuickChip(SituationType.lost,       '🗺️ Đi lạc'),
  _QuickChip(SituationType.drowning,   '🌊 Đuối nước'),
  _QuickChip(SituationType.fire,       '🔥 Cháy'),
  _QuickChip(SituationType.poisoning,  '☠️ Ngộ độc'),
  _QuickChip(SituationType.fall,       '🤕 Té ngã'),
];

// ======================== MAIN WIDGET ========================
class TaoTinTab extends StatefulWidget {
  const TaoTinTab({super.key});
  @override
  State<TaoTinTab> createState() => _TaoTinTabState();
}

class _TaoTinTabState extends State<TaoTinTab> {
  final _msgCtrl = TextEditingController();
  bool _isLoading = false;

  // Multi-select targets
  bool _targetAll = true;
  bool _targetRelatives = false;
  bool _targetAuthorities = false;

  // Sub-options cơ quan chức năng
  bool _targetPolice = true;
  bool _targetFire = true;
  bool _targetMedical = true;

  List<String> _selectedRelativeIds = [];

  // AI detection
  SituationType? _detectedSituation;
  String _lastAnalyzeText = '';

  @override
  void initState() {
    super.initState();
    _msgCtrl.addListener(_onTextChanged);
  }

  void _onTextChanged() {
    final text = _msgCtrl.text.trim();
    if (text == _lastAnalyzeText) return;
    _lastAnalyzeText = text;
    if (text.length < 3) {
      if (_detectedSituation != null) {
        setState(() => _detectedSituation = null);
      }
      return;
    }
    _analyzeText(text);
  }

  void _analyzeText(String text) {
    final detected = _detectSituation(text);
    if (mounted && detected != _detectedSituation) {
      setState(() {
        _detectedSituation = detected;
        if (detected == SituationType.kidnap) {
          _targetAll = false;
          _targetRelatives = true;
          _targetAuthorities = true;
        }
      });
    }
  }

  SituationType? _detectSituation(String text) {
    final lower = text.toLowerCase();
    const priority = [
      SituationType.kidnap,
      SituationType.heartAttack,
      SituationType.drowning,
      SituationType.assault,
      SituationType.accident,
      SituationType.fire,
      SituationType.poisoning,
      SituationType.fall,
      SituationType.lost,
    ];
    for (final type in priority) {
      final keywords = _situationKeywords[type]!;
      if (keywords.any((kw) => lower.contains(kw))) return type;
    }
    return null;
  }

  void _onChipTap(_QuickChip chip) {
    final meta = _situationMeta[chip.type]!;
    _msgCtrl.text = meta.defaultMessage;
    _msgCtrl.selection = TextSelection.fromPosition(
      TextPosition(offset: _msgCtrl.text.length),
    );
    setState(() {
      _detectedSituation = chip.type;
      if (chip.type == SituationType.kidnap) {
        _targetAll = false;
        _targetRelatives = true;
        _targetAuthorities = true;
      }
    });
  }

  @override
  void dispose() {
    _msgCtrl.removeListener(_onTextChanged);
    _msgCtrl.dispose();
    super.dispose();
  }

  bool get _hasAnyTarget =>
      _targetAll || _targetRelatives || _targetAuthorities;

  bool get _isKidnap => _detectedSituation == SituationType.kidnap;

  // ==================== GỬI CẦU CỨU ====================
  Future<void> _sendCauCuu(List<RelativeModel> relatives) async {
    final user = context.read<AppProvider>().currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Vui lòng đăng nhập lại'),
          backgroundColor: AppColors.warning));
      return;
    }

    if (!_hasAnyTarget) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Vui lòng chọn ít nhất một đối tượng nhận'),
          backgroundColor: AppColors.warning));
      return;
    }

    if (_targetRelatives &&
        !_targetAll &&
        _selectedRelativeIds.isEmpty &&
        !_isKidnap) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Vui lòng chọn ít nhất một người thân'),
          backgroundColor: AppColors.warning));
      return;
    }

    final confirmed = await _showConfirmDialog();
    if (!confirmed) return;

    setState(() => _isLoading = true);
    HapticFeedback.heavyImpact();

    try {
      final position = await LocationService.instance.getCurrentPosition();
      final lat = position?.latitude ?? user.latitude ?? 10.7769;
      final lng = position?.longitude ?? user.longitude ?? 106.7009;

      final meta =
      _detectedSituation != null ? _situationMeta[_detectedSituation!]! : null;
      final message = _msgCtrl.text.trim().isEmpty
          ? (meta?.defaultMessage ?? 'Cần giúp đỡ khẩn cấp!')
          : _msgCtrl.text.trim();

      String? emergencyId;

      if (_isKidnap) {
        final relativeUserIds = _selectedRelativeIds.isNotEmpty
            ? relatives
            .where((r) => _selectedRelativeIds.contains(r.id) && r.userId != null)
            .map((r) => r.userId!)
            .toList()
            : relatives
            .where((r) => r.userId != null)
            .map((r) => r.userId!)
            .toList();

        emergencyId = await EmergencyService.instance.sendKidnapEmergency(
          user: user,
          latitude: lat,
          longitude: lng,
          message: message,
          relativeIds: relativeUserIds,
        );
      } else {
        // Xác định target (ưu tiên: nếu cả all + relatives + authorities thì dùng all)
        EmergencyTarget target;
        if (_targetAll) {
          target = EmergencyTarget.all;
        } else if (_targetRelatives && _targetAuthorities) {
          target = EmergencyTarget.all; // gửi rộng nhất
        } else if (_targetRelatives) {
          target = EmergencyTarget.relatives;
        } else {
          target = EmergencyTarget.authorities;
        }

        final relativeUserIds = (_targetRelatives && !_targetAll)
            ? relatives
            .where((r) => _selectedRelativeIds.contains(r.id) && r.userId != null)
            .map((r) => r.userId!)
            .toList()
            : null;

        emergencyId = await EmergencyService.instance.sendEmergency(
          user: user,
          latitude: lat,
          longitude: lng,
          message: message,
          target: target,
          targetRelativeIds: relativeUserIds,
          notifyAuthorities: _targetAuthorities,
          notifyPolice: _targetPolice,
          notifyFire: _targetFire,
          notifyMedical: _targetMedical,
        );
      }

      if (mounted) {
        setState(() => _isLoading = false);
        if (emergencyId != null) {
          _msgCtrl.clear();
          final wasKidnap = _isKidnap;
          setState(() {
            _selectedRelativeIds.clear();
            _targetAll = true;
            _targetRelatives = false;
            _targetAuthorities = false;
            _detectedSituation = null;
          });
          _navigateToSosScreen(isKidnap: wasKidnap, message: message);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('Không thể gửi. Kiểm tra kết nối mạng.'),
              backgroundColor: AppColors.primary));
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Lỗi: $e'),
              backgroundColor: AppColors.primary),
        );
      }
    }
  }

  void _navigateToSosScreen({required bool isKidnap, String? message}) {
    if (!mounted) return;
    if (isKidnap) {
      Navigator.push(context,
          MaterialPageRoute(builder: (_) => const KidnapSosScreen()));
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => SosActiveScreen(customMessage: message)),
      );
    }
  }

  Future<bool> _showConfirmDialog() async {
    final sit = _detectedSituation;
    final meta = sit != null ? _situationMeta[sit] : null;

    // Tóm tắt gửi đến
    final List<String> targets = [];
    if (_targetAll) targets.add('Tất cả trong 5km');
    if (_targetRelatives && !_targetAll)
      targets.add('${_selectedRelativeIds.length} người thân');
    if (_targetAuthorities) {
      final subs = <String>[];
      if (_targetPolice) subs.add('113');
      if (_targetFire) subs.add('114');
      if (_targetMedical) subs.add('115');
      targets.add('Cơ quan (${subs.join(', ')})');
    }

    return await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape:
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(children: [
          Icon(meta?.icon ?? Icons.warning_amber,
              color: meta?.color ?? AppColors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _isKidnap
                  ? 'Xác nhận chế độ BẮT CÓC'
                  : (meta != null
                  ? 'Gửi cầu cứu: ${meta.emoji} ${meta.label}'
                  : 'Xác nhận cầu cứu'),
              style:
              const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ]),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          if (meta != null)
            Container(
              padding: const EdgeInsets.all(10),
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: meta.color.withOpacity(0.07),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: meta.color.withOpacity(0.35)),
              ),
              child: Text(meta.aiHint,
                  style: TextStyle(color: meta.color, fontSize: 12)),
            ),
          Text(_isKidnap
              ? 'Xác nhận kích hoạt chế độ bí mật bắt cóc?'
              : 'Bạn có chắc muốn gửi tín hiệu cầu cứu?'),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: (meta?.color ?? AppColors.primary).withOpacity(0.07),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('📡 Gửi đến:',
                    style: TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 12)),
                const SizedBox(height: 4),
                ...targets.map((t) => Text('• $t',
                    style: TextStyle(
                        color: meta?.color ?? AppColors.primary,
                        fontWeight: FontWeight.w600,
                        fontSize: 12))),
              ],
            ),
          ),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Hủy')),
          ElevatedButton.icon(
            onPressed: () => Navigator.pop(context, true),
            icon: Icon(meta?.icon ?? Icons.send, size: 18),
            label: Text(_isKidnap ? 'Kích hoạt bí mật' : 'Gửi ngay'),
            style: ElevatedButton.styleFrom(
                backgroundColor: meta?.color ?? AppColors.primary),
          ),
        ],
      ),
    ) ??
        false;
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
      body: user == null
          ? const Center(child: CircularProgressIndicator())
          : StreamBuilder<List<RelativeModel>>(
        stream: RelativesService.instance.getRelatives(user.uid),
        builder: (context, snapshot) {
          final relatives = snapshot.data ?? [];
          return _buildBody(user, relatives);
        },
      ),
    );
  }

  Widget _buildBody(dynamic user, List<RelativeModel> relatives) {
    final sit = _detectedSituation;
    final meta = sit != null ? _situationMeta[sit] : null;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ======== THÔNG TIN TỰ ĐỘNG ========
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.accent.withOpacity(0.2)),
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withOpacity(0.04), blurRadius: 6)
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const Icon(Icons.info_outline,
                      color: AppColors.accent, size: 16),
                  const SizedBox(width: 6),
                  const Text('Thông tin của bạn',
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: AppColors.accent)),
                  const Spacer(),
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                        color: AppColors.success, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 4),
                  const Text('Sẵn sàng',
                      style:
                      TextStyle(color: AppColors.success, fontSize: 11)),
                ]),
                const Divider(height: 16),
                _Row(Icons.person, 'Họ tên', user?.fullName ?? '---'),
                _Row(Icons.phone, 'SĐT', user?.phoneNumber ?? '---'),
                _Row(Icons.email_outlined, 'Email', user?.email ?? '---'),
                _Row(
                  Icons.location_on,
                  'GPS',
                  user?.latitude != null
                      ? '${user.latitude.toStringAsFixed(4)}, ${user.longitude.toStringAsFixed(4)}'
                      : 'Đang xác định...',
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // ======== MÔ TẢ + AI ========
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: meta != null
                  ? Border.all(color: meta.color.withOpacity(0.4), width: 2)
                  : null,
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withOpacity(0.04), blurRadius: 6)
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                  child: Row(children: [
                    const Text('Mô tả tình huống',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: AppColors.textPrimary)),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.purple.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.auto_awesome,
                              size: 11, color: Colors.purple),
                          SizedBox(width: 3),
                          Text('AI phân tích',
                              style: TextStyle(
                                  fontSize: 10, color: Colors.purple)),
                        ],
                      ),
                    ),
                  ]),
                ),
                TextField(
                  controller: _msgCtrl,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    hintText:
                    'Mô tả tình huống bạn gặp phải... AI sẽ tự nhận dạng\n'
                        'hoặc chọn nhanh bên dưới ↓',
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.all(16),
                    hintStyle: TextStyle(
                        color: AppColors.textSecondary, fontSize: 13),
                  ),
                ),

                // Quick Chips
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Chọn nhanh tình huống:',
                          style: TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w500)),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: _quickChips.map((chip) {
                          final chipMeta = _situationMeta[chip.type]!;
                          final isSelected = _detectedSituation == chip.type;
                          return GestureDetector(
                            onTap: () => _onChipTap(chip),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? chipMeta.color.withOpacity(0.15)
                                    : Colors.grey.shade100,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: isSelected
                                      ? chipMeta.color
                                      : Colors.grey.shade300,
                                  width: isSelected ? 1.5 : 1,
                                ),
                              ),
                              child: Text(chip.text,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: isSelected
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                    color: isSelected
                                        ? chipMeta.color
                                        : AppColors.textPrimary,
                                  )),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),

                // AI Detected Banner
                if (meta != null)
                  Container(
                    margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: meta.color.withOpacity(0.07),
                      borderRadius: BorderRadius.circular(12),
                      border:
                      Border.all(color: meta.color.withOpacity(0.35)),
                    ),
                    child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(meta.icon, color: meta.color, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(meta.aiHint,
                                style: TextStyle(
                                    color: meta.color,
                                    fontSize: 12,
                                    height: 1.5)),
                          ),
                          GestureDetector(
                            onTap: () =>
                                setState(() => _detectedSituation = null),
                            child: Icon(Icons.close,
                                color: meta.color, size: 16),
                          ),
                        ]),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // ======== ĐỐI TƯỢNG NHẬN (MULTI-SELECT) ========
          if (!_isKidnap)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withOpacity(0.04), blurRadius: 6)
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(children: [
                    Icon(Icons.send, color: AppColors.primary, size: 18),
                    SizedBox(width: 8),
                    Text('Gửi cầu cứu đến',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: AppColors.textPrimary)),

                  ]),
                  const SizedBox(height: 12),

                  // --- TẤT CẢ MỌI NGƯỜI ---
                  _CheckTargetBtn(
                    icon: Icons.people,
                    title: 'Tất cả mọi người',
                    subtitle: 'Thông báo đến tất cả trong bán kính 5km',
                    selected: _targetAll,
                    onTap: () => setState(() => _targetAll = !_targetAll),
                  ),
                  const SizedBox(height: 8),

                  // --- CHỈ NGƯỜI THÂN ---
                  _CheckTargetBtn(
                    icon: Icons.family_restroom,
                    title: 'Chỉ người thân',
                    subtitle:
                    'Chỉ thông báo đến danh sách người thân đã lưu',
                    selected: _targetRelatives,
                    onTap: () => setState(
                            () => _targetRelatives = !_targetRelatives),
                  ),

                  // Sub-list người thân
                  if (_targetRelatives) ...[
                    const SizedBox(height: 8),
                    if (relatives.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(12),
                        margin: const EdgeInsets.only(left: 16),
                        decoration: BoxDecoration(
                          color: Colors.orange.shade50,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                                'Chưa có người thân. Thêm trong mục Tài Khoản → Danh sách người thân.',
                                style: TextStyle(
                                    color: AppColors.warning, fontSize: 13)),
                            const SizedBox(height: 6),
                            TextButton.icon(
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) => const RelativesScreen()),
                              ),
                              icon: const Icon(Icons.person_add, size: 16),
                              label: const Text('Thêm người thân ngay'),
                            ),
                          ],
                        ),
                      )
                    else
                      Container(
                        margin: const EdgeInsets.only(left: 16),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: Column(
                          children: [
                            Row(children: [
                              Text(
                                'Chọn người thân (${_selectedRelativeIds.length}/${relatives.length})',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12),
                              ),
                              const Spacer(),
                              TextButton(
                                onPressed: () => setState(() {
                                  if (_selectedRelativeIds.length ==
                                      relatives.length) {
                                    _selectedRelativeIds.clear();
                                  } else {
                                    _selectedRelativeIds = relatives
                                        .map((r) => r.id)
                                        .toList();
                                  }
                                }),
                                child: Text(
                                  _selectedRelativeIds.length ==
                                      relatives.length
                                      ? 'Bỏ chọn tất cả'
                                      : 'Chọn tất cả',
                                  style: const TextStyle(
                                      color: AppColors.primary,
                                      fontSize: 11),
                                ),
                              ),
                            ]),
                            ...relatives.map((r) {
                              final sel =
                              _selectedRelativeIds.contains(r.id);
                              return GestureDetector(
                                onTap: () => setState(() {
                                  if (sel) {
                                    _selectedRelativeIds.remove(r.id);
                                  } else {
                                    _selectedRelativeIds.add(r.id);
                                  }
                                }),
                                child: Container(
                                  margin:
                                  const EdgeInsets.only(top: 6),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: sel
                                        ? AppColors.primaryLight
                                        : Colors.white,
                                    borderRadius:
                                    BorderRadius.circular(8),
                                    border: Border.all(
                                        color: sel
                                            ? AppColors.primary
                                            : Colors.grey.shade200),
                                  ),
                                  child: Row(children: [
                                    Icon(
                                      sel
                                          ? Icons.check_circle
                                          : Icons
                                          .radio_button_unchecked,
                                      color: sel
                                          ? AppColors.primary
                                          : Colors.grey.shade400,
                                      size: 18,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                        children: [
                                          Text(r.name,
                                              style: const TextStyle(
                                                  fontWeight:
                                                  FontWeight.w600,
                                                  fontSize: 13)),
                                          Text(r.phoneNumber,
                                              style: const TextStyle(
                                                  color: AppColors
                                                      .textSecondary,
                                                  fontSize: 11)),
                                        ],
                                      ),
                                    ),
                                    if (r.userId != null)
                                      Container(
                                        padding:
                                        const EdgeInsets.symmetric(
                                            horizontal: 5,
                                            vertical: 2),
                                        decoration: BoxDecoration(
                                          color: AppColors.success
                                              .withOpacity(0.1),
                                          borderRadius:
                                          BorderRadius.circular(5),
                                        ),
                                        child: const Text('Có app',
                                            style: TextStyle(
                                                color:
                                                AppColors.success,
                                                fontSize: 10,
                                                fontWeight:
                                                FontWeight.bold)),
                                      ),
                                  ]),
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    const SizedBox(height: 8),
                  ],

                  // --- CƠ QUAN CHỨC NĂNG ---
                  _CheckTargetBtn(
                    icon: Icons.account_balance,
                    title: 'Cơ quan chức năng',
                    subtitle:
                    'Gửi đến Công an 113, Cứu hỏa 114, Cấp cứu 115',
                    selected: _targetAuthorities,
                    onTap: () => setState(() {
                      _targetAuthorities = !_targetAuthorities;
                      if (_targetAuthorities) {
                        // Mặc định bật cả 3
                        _targetPolice = true;
                        _targetFire = true;
                        _targetMedical = true;
                      }
                    }),
                  ),

                  // Sub-options cơ quan
                  if (_targetAuthorities) ...[
                    const SizedBox(height: 8),
                    Container(
                      margin: const EdgeInsets.only(left: 16),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Column(
                        children: [
                          const Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'Chọn cơ quan cụ thể:',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textSecondary),
                            ),
                          ),
                          const SizedBox(height: 8),
                          _SubAuthorityCheckbox(
                            icon: Icons.local_police,
                            iconColor: const Color(0xFF1565C0),
                            title: 'Công an 113',
                            subtitle: 'Cảnh sát & an ninh trật tự',
                            selected: _targetPolice,
                            onTap: () => setState(
                                    () => _targetPolice = !_targetPolice),
                          ),
                          const SizedBox(height: 6),
                          _SubAuthorityCheckbox(
                            icon: Icons.local_fire_department,
                            iconColor: const Color(0xFFDD2C00),
                            title: 'Cứu hỏa 114',
                            subtitle: 'Phòng cháy chữa cháy',
                            selected: _targetFire,
                            onTap: () =>
                                setState(() => _targetFire = !_targetFire),
                          ),
                          const SizedBox(height: 6),
                          _SubAuthorityCheckbox(
                            icon: Icons.local_hospital,
                            iconColor: const Color(0xFF00897B),
                            title: 'Cấp cứu 115',
                            subtitle: 'Y tế & cấp cứu khẩn',
                            selected: _targetMedical,
                            onTap: () => setState(
                                    () => _targetMedical = !_targetMedical),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
              ),
            )
          else
          // Banner giải thích chế độ bắt cóc
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF0D1B2A),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(children: [
                const Row(children: [
                  Icon(Icons.shield_outlined,
                      color: Colors.white70, size: 18),
                  SizedBox(width: 8),
                  Text('Routing Redirection (Chế độ bắt cóc)',
                      style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 13)),
                ]),
                const SizedBox(height: 10),
                _KidnapInfoRow(Icons.people, 'Người thân',
                    'Nhận thông báo bí mật ngay lập tức', Colors.greenAccent),
                const SizedBox(height: 6),
                _KidnapInfoRow(Icons.local_police, 'Cơ quan công an',
                    'Theo dõi GPS real-time qua Web Admin',
                    Colors.lightBlueAccent),
                const SizedBox(height: 6),
                _KidnapInfoRow(Icons.block, 'Cộng đồng (all)',
                    'BỊ TẮT — kẻ bắt cóc không nhận thông báo',
                    Colors.redAccent),
              ]),
            ),

          const SizedBox(height: 28),

          // ======== NÚT CẦU CỨU ========
          _isKidnap
              ? _KidnapSubmitButton(
            isLoading: _isLoading,
            onPressed:
            _isLoading ? null : () => _sendCauCuu(relatives),
          )
              : _PulsingSubmitButton(
            situationMeta: meta,
            isLoading: _isLoading,
            onPressed:
            _isLoading ? null : () => _sendCauCuu(relatives),
          ),
          const SizedBox(height: 8),
          Center(
            child: Text(
              _isKidnap
                  ? 'Chế độ bí mật — không âm thanh, không rung'
                  : (meta != null
                  ? '${meta.emoji} AI nhận dạng: ${meta.label} — Nhấn để gửi cầu cứu'
                  : 'Nhấn để gửi tín hiệu cầu cứu đến mọi người xung quanh'),
              style: const TextStyle(
                  color: AppColors.textSecondary, fontSize: 12),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }
}

// ======================== HELPER WIDGETS ========================

// Nút chọn multi-select (checkbox style)
class _CheckTargetBtn extends StatelessWidget {
  final IconData icon;
  final String title, subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _CheckTargetBtn({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: selected ? AppColors.primaryLight : Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: selected ? AppColors.primary : Colors.grey.shade200,
            width: selected ? 2 : 1),
      ),
      child: Row(children: [
        Icon(icon,
            color: selected ? AppColors.primary : AppColors.textSecondary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: selected
                          ? AppColors.primary
                          : AppColors.textPrimary)),
              Text(subtitle,
                  style: const TextStyle(
                      color: AppColors.textSecondary, fontSize: 12)),
            ],
          ),
        ),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: selected
              ? const Icon(Icons.check_box,
              color: AppColors.primary, key: ValueKey(true))
              : const Icon(Icons.check_box_outline_blank,
              color: AppColors.textSecondary, key: ValueKey(false)),
        ),
      ]),
    ),
  );
}

// Sub-checkbox cho từng cơ quan chức năng
class _SubAuthorityCheckbox extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title, subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _SubAuthorityCheckbox({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding:
      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: selected ? iconColor.withOpacity(0.07) : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
            color: selected
                ? iconColor.withOpacity(0.5)
                : Colors.grey.shade200),
      ),
      child: Row(children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: iconColor.withOpacity(0.12),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: iconColor, size: 20),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: selected
                          ? iconColor
                          : AppColors.textPrimary)),
              Text(subtitle,
                  style: const TextStyle(
                      color: AppColors.textSecondary, fontSize: 11)),
            ],
          ),
        ),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: selected
              ? Icon(Icons.check_circle,
              color: iconColor, key: const ValueKey(true))
              : Icon(Icons.radio_button_unchecked,
              color: Colors.grey.shade400,
              key: const ValueKey(false)),
        ),
      ]),
    ),
  );
}

class _KidnapInfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String desc;
  final Color color;
  const _KidnapInfoRow(this.icon, this.label, this.desc, this.color);

  @override
  Widget build(BuildContext context) => Row(children: [
    Icon(icon, color: color, size: 15),
    const SizedBox(width: 8),
    SizedBox(
        width: 85,
        child: Text(label,
            style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.bold))),
    Expanded(
        child: Text(desc,
            style: const TextStyle(
                color: Colors.white60, fontSize: 11))),
  ]);
}

class _Row extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _Row(this.icon, this.label, this.value);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(children: [
      Icon(icon, size: 15, color: AppColors.textSecondary),
      const SizedBox(width: 8),
      SizedBox(
          width: 50,
          child: Text('$label:',
              style: const TextStyle(
                  color: AppColors.textSecondary, fontSize: 12))),
      Expanded(
          child: Text(value,
              style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w500,
                  fontSize: 13),
              overflow: TextOverflow.ellipsis)),
    ]),
  );
}

// Nút cầu cứu thông thường (pulsing)
class _PulsingSubmitButton extends StatefulWidget {
  final bool isLoading;
  final VoidCallback? onPressed;
  final _SituationMeta? situationMeta;
  const _PulsingSubmitButton(
      {super.key,
        required this.isLoading,
        required this.onPressed,
        this.situationMeta});
  @override
  State<_PulsingSubmitButton> createState() => _PulsingSubmitButtonState();
}

class _PulsingSubmitButtonState extends State<_PulsingSubmitButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  @override
  void initState() {
    super.initState();
    _controller =
    AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))
      ..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _buildRipple(Color color, double scale, double opacity) {
    return Transform.scale(
      scale: scale,
      child: Container(
        width: double.infinity,
        height: 64,
        decoration: BoxDecoration(
          color: color.withOpacity(opacity.clamp(0.0, 1.0)),
          borderRadius: BorderRadius.circular(16),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final meta = widget.situationMeta;
    final color = meta?.color ?? AppColors.primary;
    final label = meta != null
        ? 'CẦU CỨU: ${meta.emoji} ${meta.label.toUpperCase()}'
        : 'CẦU CỨU';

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
              if (!widget.isLoading) ...[
                _buildRipple(color, 1.0 + (_controller.value * 0.3),
                    (1.0 - _controller.value) * 0.5),
                _buildRipple(
                    color,
                    1.0 + (((_controller.value + 0.5) % 1.0) * 0.3),
                    (1.0 - ((_controller.value + 0.5) % 1.0)) * 0.5),
              ],
              SizedBox(
                width: double.infinity,
                height: 64,
                child: ElevatedButton.icon(
                  onPressed: widget.isLoading ? null : widget.onPressed,
                  icon: widget.isLoading
                      ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2))
                      : const Text('🚨',
                      style: TextStyle(fontSize: 22)),
                  label: Text(
                    widget.isLoading ? 'Đang gửi...' : label,
                    style: TextStyle(
                        fontSize: meta != null ? 16 : 22,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: color,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                    elevation: 8,
                    shadowColor: color.withOpacity(0.5),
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

// Nút chế độ bắt cóc
class _KidnapSubmitButton extends StatefulWidget {
  final bool isLoading;
  final VoidCallback? onPressed;
  const _KidnapSubmitButton(
      {super.key, required this.isLoading, required this.onPressed});
  @override
  State<_KidnapSubmitButton> createState() => _KidnapSubmitButtonState();
}

class _KidnapSubmitButtonState extends State<_KidnapSubmitButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  @override
  void initState() {
    super.initState();
    _controller =
    AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))
      ..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const navyColor = Color(0xFF0D47A1);
    return SizedBox(
      width: double.infinity,
      height: 64,
      child: ElevatedButton.icon(
        onPressed: widget.isLoading ? null : widget.onPressed,
        icon: widget.isLoading
            ? const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
                color: Colors.white, strokeWidth: 2))
            : const Icon(Icons.shield, size: 24),
        label: Text(
          widget.isLoading ? 'Đang gửi bí mật...' : 'GỬI BÍ MẬT (BẮT CÓC)',
          style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: navyColor,
          foregroundColor: Colors.white,
          shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          elevation: 8,
          shadowColor: navyColor.withOpacity(0.5),
        ),
      ),
    );
  }
}