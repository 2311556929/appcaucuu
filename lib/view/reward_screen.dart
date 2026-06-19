// lib/view/reward_screen.dart
import 'package:appcaucuu/app_provider.dart';
import 'package:appcaucuu/service/reward_service.dart';
import 'package:appcaucuu/theme/constant.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class RewardScreen extends StatefulWidget {
  const RewardScreen({super.key});

  @override
  State<RewardScreen> createState() => _RewardScreenState();
}

class _RewardScreenState extends State<RewardScreen> {
  final _rewardService = RewardService.instance;
  RewardProfile? _profile; // Thay đổi từ Map sang RewardProfile Model chuẩn của bạn
  List<dynamic> _leaderboard = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadRewardData();
  }

  Future<void> _loadRewardData() async {
    final user = context.read<AppProvider>().currentUser;
    if (user == null) return;

    try {
      // Gọi chính xác phương thức getProfile định nghĩa trong RewardService
      final profileData = await _rewardService.getProfile(user.uid);
      final leaderboardData = await _rewardService.getLeaderboard();

      if (mounted) {
        setState(() {
          _profile = profileData;
          _leaderboard = leaderboardData;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Lỗi tải phần thưởng: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(child: CircularProgressIndicator(color: AppColors.primary)),
      );
    }

    // Khai báo an toàn dữ liệu từ đối tượng RewardProfile Model
    final totalRescues = _profile?.totalRescues ?? 0;
    final totalPoints = _profile?.totalPoints ?? 0;
    final userRankName = _profile?.rank ?? 'Tân binh';
    final userRankEmoji = _profile?.rankEmoji ?? '🌱';
    final earnedBadgeIds = _profile?.earnedBadgeIds ?? [];

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Hệ thống Khen thưởng'),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- KHỐI THỐNG KÊ TỔNG QUAN ---
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFFFB300), Color(0xFFF57C00)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
                boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 10, offset: Offset(0, 4))],
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildStatItem('🛸 Số Ca Cứu', '$totalRescues', Colors.white),
                      Container(width: 1, height: 40, color: Colors.white30),
                      _buildStatItem('⭐ Điểm Tích Lũy', '$totalPoints', Colors.white),
                    ],
                  ),
                  const Divider(color: Colors.white24, height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(userRankEmoji, style: const TextStyle(fontSize: 20)),
                      const SizedBox(width: 8),
                      Text(
                        'Danh hiệu: $userRankName',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                    ],
                  )
                ],
              ),
            ),
            const SizedBox(height: 24),

            // --- DANH SÁCH HUY HIỆU ---
            // --- DANH SÁCH HUY HIỆU (ĐÃ FIX RESPONSIVE) ---
            const Text(
              '🏅 Huy hiệu Anh hùng',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 12),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,       // Giữ nguyên 2 cột
                crossAxisSpacing: 12,    // Khoảng cách ngang giữa các ô
                mainAxisSpacing: 12,     // Khoảng cách dọc giữa các ô
                // Thay vì dùng 1.25, tỷ lệ 1.1 hoặc 1.05 giúp ô vuông vắn hơn,
                // tạo đủ không gian thẳng đứng cho cả Icon + Tiêu đề + Mô tả mà không sợ tràn chữ.
                childAspectRatio: 1.1,
              ),
              itemCount: kAllBadges.length,
              itemBuilder: (context, index) {
                final badge = kAllBadges[index];
                final isEarned = earnedBadgeIds.contains(badge.id);

                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                  decoration: BoxDecoration(
                    color: isEarned ? Colors.white : Colors.grey[200],
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isEarned ? const Color(0xFFFFB300).withOpacity(0.5) : Colors.transparent,
                      width: 1.5,
                    ),
                    boxShadow: isEarned ? [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.03),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      )
                    ] : null,
                  ),
                  child: Opacity(
                    opacity: isEarned ? 1.0 : 0.45,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Sử dụng LayoutBuilder hoặc FittedBox cho Icon để nó tự thu nhỏ lại trên máy màn hình bé
                        Expanded(
                          flex: 3,
                          child: Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(badge.emoji, style: const TextStyle(fontSize: 32)),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        // Tiêu đề Huy hiệu tự động co giãn size chữ khi màn hình quá chật
                        Expanded(
                          flex: 2,
                          child: Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                badge.name,
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        // Mô tả chi tiết: Giới hạn dòng và tự động thu nhỏ tránh đẩy giao diện xuống
                        Expanded(
                          flex: 3,
                          child: Align(
                            alignment: Alignment.topCenter,
                            child: Text(
                              badge.description,
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 10, color: Colors.grey[600], height: 1.2),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 24),

            // --- BẢNG XẾP HẠNG ANH HÙNG ---
            const Text(
              '🏆 Bảng xếp hạng cứu hộ',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: _leaderboard.isEmpty
                  ? const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: Text('Chưa có dữ liệu xếp hạng')),
              )
                  : ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _leaderboard.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final entry = _leaderboard[index];

                  Widget rankWidget;
                  if (entry.rank == 1) {
                    rankWidget = const Text('🥇', style: TextStyle(fontSize: 22));
                  } else if (entry.rank == 2) {
                    rankWidget = const Text('🥈', style: TextStyle(fontSize: 22));
                  } else if (entry.rank == 3) {
                    rankWidget = const Text('🥉', style: TextStyle(fontSize: 22));
                  } else {
                    rankWidget = CircleAvatar(
                      radius: 11,
                      backgroundColor: Colors.grey[200],
                      child: Text('${entry.rank}', style: const TextStyle(fontSize: 11, color: Colors.black)),
                    );
                  }

                  return ListTile(
                    leading: SizedBox(width: 30, child: Center(child: rankWidget)),
                    title: Row(
                      children: [
                        Text(entry.topBadgeEmoji, style: const TextStyle(fontSize: 16)),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            entry.name,
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    subtitle: Text('${entry.totalRescues} lần cứu hộ thành công', style: const TextStyle(fontSize: 12)),
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFB300).withOpacity(0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${entry.totalPoints} pts',
                        style: const TextStyle(color: Color(0xFFE65100), fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem(String label, String value, Color color) {
    return Column(
      children: [
        Text(label, style: TextStyle(color: color.withOpacity(0.8), fontSize: 13)),
        const SizedBox(height: 4),
        Text(value, style: TextStyle(color: color, fontSize: 24, fontWeight: FontWeight.bold)),
      ],
    );
  }
}