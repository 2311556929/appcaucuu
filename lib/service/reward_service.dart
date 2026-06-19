// lib/service/reward_service.dart
// Hệ thống khen thưởng cho người đã cứu người
// Tích hợp với rescue_sessions: khi ca hoàn thành → tự động cấp điểm + huy hiệu

import 'package:cloud_firestore/cloud_firestore.dart';

// =====================================================================
// MODEL: Huy hiệu
// =====================================================================
class Badge {
  final String id;
  final String name;
  final String description;
  final String emoji;
  final int requiredRescues; // số lần cứu để mở khóa
  final String tier;         // 'bronze' | 'silver' | 'gold' | 'diamond'

  const Badge({
    required this.id,
    required this.name,
    required this.description,
    required this.emoji,
    required this.requiredRescues,
    required this.tier,
  });
}

// Danh sách tất cả huy hiệu (định nghĩa tĩnh)
const List<Badge> kAllBadges = [
  Badge(
    id: 'first_rescue',
    name: 'Anh hùng đầu tiên',
    description: 'Hoàn thành ca cứu hộ đầu tiên trong đời',
    emoji: '🦸',
    requiredRescues: 1,
    tier: 'bronze',
  ),
  Badge(
    id: 'rescuer_3',
    name: 'Người bảo vệ',
    description: 'Cứu thành công 3 người',
    emoji: '🛡️',
    requiredRescues: 3,
    tier: 'bronze',
  ),
  Badge(
    id: 'rescuer_5',
    name: 'Chiến binh cộng đồng',
    description: 'Cứu thành công 5 người',
    emoji: '⚔️',
    requiredRescues: 5,
    tier: 'silver',
  ),
  Badge(
    id: 'rescuer_10',
    name: 'Hiệp sĩ bóng đêm',
    description: 'Cứu thành công 10 người — một người hùng thật sự',
    emoji: '🌟',
    requiredRescues: 10,
    tier: 'silver',
  ),
  Badge(
    id: 'rescuer_25',
    name: 'Thiên thần hộ mệnh',
    description: '25 cuộc đời được bảo vệ nhờ bạn',
    emoji: '👼',
    requiredRescues: 25,
    tier: 'gold',
  ),
  Badge(
    id: 'rescuer_50',
    name: 'Huyền thoại cứu hộ',
    description: '50 ca cứu thành công — bạn là truyền thuyết',
    emoji: '🏆',
    requiredRescues: 50,
    tier: 'gold',
  ),
  Badge(
    id: 'rescuer_100',
    name: 'Vĩ nhân của nhân dân',
    description: '100 người được cứu — tên bạn sẽ được ghi nhớ mãi',
    emoji: '💎',
    requiredRescues: 100,
    tier: 'diamond',
  ),
];

// =====================================================================
// MODEL: Hồ sơ khen thưởng của người dùng
// =====================================================================
class RewardProfile {
  final String userId;
  final int totalRescues;     // tổng số ca cứu thành công
  final int totalPoints;      // tổng điểm tích lũy
  final List<String> earnedBadgeIds; // danh sách id huy hiệu đã nhận
  final DateTime? lastRescueAt;

  RewardProfile({
    required this.userId,
    required this.totalRescues,
    required this.totalPoints,
    required this.earnedBadgeIds,
    this.lastRescueAt,
  });

  factory RewardProfile.empty(String uid) => RewardProfile(
    userId: uid,
    totalRescues: 0,
    totalPoints: 0,
    earnedBadgeIds: [],
  );

  factory RewardProfile.fromMap(Map<String, dynamic> map, String uid) {
    return RewardProfile(
      userId: uid,
      totalRescues: (map['totalRescues'] as num?)?.toInt() ?? 0,
      totalPoints: (map['totalPoints'] as num?)?.toInt() ?? 0,
      earnedBadgeIds: List<String>.from(map['earnedBadgeIds'] ?? []),
      lastRescueAt: (map['lastRescueAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() => {
    'userId': userId,
    'totalRescues': totalRescues,
    'totalPoints': totalPoints,
    'earnedBadgeIds': earnedBadgeIds,
    'lastRescueAt': lastRescueAt != null
        ? Timestamp.fromDate(lastRescueAt!)
        : FieldValue.serverTimestamp(),
  };

  // Tính rank dựa trên số ca cứu
  String get rank {
    if (totalRescues == 0) return 'Tân binh';
    if (totalRescues < 3) return 'Người tốt bụng';
    if (totalRescues < 10) return 'Người bảo vệ';
    if (totalRescues < 25) return 'Hiệp sĩ';
    if (totalRescues < 50) return 'Anh hùng';
    if (totalRescues < 100) return 'Huyền thoại';
    return 'Vĩ nhân';
  }

  String get rankEmoji {
    if (totalRescues == 0) return '🌱';
    if (totalRescues < 3) return '😊';
    if (totalRescues < 10) return '🛡️';
    if (totalRescues < 25) return '⚔️';
    if (totalRescues < 50) return '🌟';
    if (totalRescues < 100) return '🏆';
    return '💎';
  }

  // Điểm cần để lên rank tiếp theo
  int get nextRankRescues {
    if (totalRescues < 1) return 1;
    if (totalRescues < 3) return 3;
    if (totalRescues < 10) return 10;
    if (totalRescues < 25) return 25;
    if (totalRescues < 50) return 50;
    if (totalRescues < 100) return 100;
    return totalRescues; // đã max
  }

  // Huy hiệu đã mở khóa
  List<Badge> get earnedBadges =>
      kAllBadges.where((b) => earnedBadgeIds.contains(b.id)).toList();

  // Huy hiệu chưa mở khóa
  List<Badge> get lockedBadges =>
      kAllBadges.where((b) => !earnedBadgeIds.contains(b.id)).toList();
}

// =====================================================================
// MODEL: Lịch sử một ca cứu hộ đã hoàn thành
// =====================================================================
class RescueRecord {
  final String id;
  final String rescuerId;
  final String victimName;
  final int pointsEarned;
  final DateTime rescuedAt;
  final String? newBadgeId; // huy hiệu mới nhận được (nếu có)

  RescueRecord({
    required this.id,
    required this.rescuerId,
    required this.victimName,
    required this.pointsEarned,
    required this.rescuedAt,
    this.newBadgeId,
  });

  factory RescueRecord.fromMap(Map<String, dynamic> map, String id) {
    return RescueRecord(
      id: id,
      rescuerId: map['rescuerId'] ?? '',
      victimName: map['victimName'] ?? 'Người dùng ẩn danh',
      pointsEarned: (map['pointsEarned'] as num?)?.toInt() ?? 100,
      rescuedAt: (map['rescuedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      newBadgeId: map['newBadgeId'],
    );
  }
}

// =====================================================================
// SERVICE
// =====================================================================
class RewardService {
  static RewardService? _instance;
  static RewardService get instance => _instance ??= RewardService._();
  RewardService._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  static const int _pointsPerRescue = 100;

  // ------------------------------------------------------------------
  // Lấy hồ sơ khen thưởng của một user
  // ------------------------------------------------------------------
  Future<RewardProfile> getProfile(String userId) async {
    final doc = await _db.collection('reward_profiles').doc(userId).get();
    if (!doc.exists) return RewardProfile.empty(userId);
    return RewardProfile.fromMap(doc.data()!, userId);
  }

  Stream<RewardProfile> watchProfile(String userId) {
    return _db
        .collection('reward_profiles')
        .doc(userId)
        .snapshots()
        .map((snap) {
      if (!snap.exists) return RewardProfile.empty(userId);
      return RewardProfile.fromMap(snap.data()!, userId);
    });
  }

  // ------------------------------------------------------------------
  // Lịch sử cứu hộ
  // ------------------------------------------------------------------
  Stream<List<RescueRecord>> watchRescueHistory(String userId) {
    return _db
        .collection('rescue_records')
        .where('rescuerId', isEqualTo: userId)
        .orderBy('rescuedAt', descending: true)
        .limit(50)
        .snapshots()
        .map((snap) => snap.docs
        .map((d) => RescueRecord.fromMap(d.data(), d.id))
        .toList());
  }

  // ------------------------------------------------------------------
  // Ghi nhận ca cứu hoàn thành → cấp điểm + huy hiệu
  // Gọi từ rescue_otp_service khi session → completed
  // ------------------------------------------------------------------
  Future<({int pointsEarned, Badge? newBadge})> recordRescue({
    required String rescuerId,
    required String victimId,
    required String victimName,
    required String emergencyId,
    required String sessionId,
  }) async {
    final profileRef = _db.collection('reward_profiles').doc(rescuerId);

    // Đọc profile hiện tại (transaction để tránh race condition)
    final result = await _db.runTransaction<Map<String, dynamic>>((txn) async {
      final snap = await txn.get(profileRef);

      final current = snap.exists
          ? RewardProfile.fromMap(snap.data()!, rescuerId)
          : RewardProfile.empty(rescuerId);

      final newRescues = current.totalRescues + 1;
      final newPoints = current.totalPoints + _pointsPerRescue;

      // Kiểm tra huy hiệu mới
      Badge? newBadge;
      final newEarned = List<String>.from(current.earnedBadgeIds);
      for (final badge in kAllBadges) {
        if (!newEarned.contains(badge.id) &&
            newRescues >= badge.requiredRescues) {
          newEarned.add(badge.id);
          newBadge = badge; // giữ huy hiệu cao nhất mới mở
        }
      }

      final updatedData = {
        'userId': rescuerId,
        'totalRescues': newRescues,
        'totalPoints': newPoints,
        'earnedBadgeIds': newEarned,
        'lastRescueAt': FieldValue.serverTimestamp(),
      };

      if (snap.exists) {
        txn.update(profileRef, updatedData);
      } else {
        txn.set(profileRef, updatedData);
      }

      return {
        'newRescues': newRescues,
        'pointsEarned': _pointsPerRescue,
        'newBadgeId': newBadge?.id,
      };
    });

    final newBadge = result['newBadgeId'] != null
        ? kAllBadges.firstWhere((b) => b.id == result['newBadgeId'])
        : null;

    // Ghi lịch sử rescue record
    await _db.collection('rescue_records').add({
      'rescuerId': rescuerId,
      'victimId': victimId,
      'victimName': victimName,
      'emergencyId': emergencyId,
      'sessionId': sessionId,
      'pointsEarned': _pointsPerRescue,
      'newBadgeId': newBadge?.id,
      'rescuedAt': FieldValue.serverTimestamp(),
    });

    // Gửi thông báo khen thưởng cho người cứu
    String notifBody = 'Bạn nhận được +${_pointsPerRescue} điểm khen thưởng!';
    if (newBadge != null) {
      notifBody += ' Và đã mở khóa huy hiệu "${newBadge.emoji} ${newBadge.name}"!';
    }
    await _db.collection('notifications').add({
      'targetUid': rescuerId,
      'title': '🎉 Cảm ơn người anh hùng!',
      'body': notifBody,
      'type': 'reward',
      'isRead': false,
      'createdAt': FieldValue.serverTimestamp(),
    });

    return (
    pointsEarned: result['pointsEarned'] as int,
    newBadge: newBadge,
    );
  }

  // ------------------------------------------------------------------
  // Bảng xếp hạng top người cứu hộ (top 10)
  // ------------------------------------------------------------------
  Future<List<_LeaderboardEntry>> getLeaderboard() async {
    final snap = await _db
        .collection('reward_profiles')
        .orderBy('totalRescues', descending: true)
        .limit(10)
        .get();

    final List<_LeaderboardEntry> entries = [];
    for (int i = 0; i < snap.docs.length; i++) {
      final data = snap.docs[i].data();
      final uid = snap.docs[i].id;
      // Lấy tên user
      final userSnap = await _db.collection('users').doc(uid).get();
      final name = userSnap.data()?['fullName'] ?? 'Người dùng';
      entries.add(_LeaderboardEntry(
        rank: i + 1,
        userId: uid,
        name: name,
        totalRescues: (data['totalRescues'] as num?)?.toInt() ?? 0,
        totalPoints: (data['totalPoints'] as num?)?.toInt() ?? 0,
        earnedBadgeIds: List<String>.from(data['earnedBadgeIds'] ?? []),
      ));
    }
    return entries;
  }
}

class _LeaderboardEntry {
  final int rank;
  final String userId;
  final String name;
  final int totalRescues;
  final int totalPoints;
  final List<String> earnedBadgeIds;

  _LeaderboardEntry({
    required this.rank,
    required this.userId,
    required this.name,
    required this.totalRescues,
    required this.totalPoints,
    required this.earnedBadgeIds,
  });

  String get topBadgeEmoji {
    for (final b in kAllBadges.reversed) {
      if (earnedBadgeIds.contains(b.id)) return b.emoji;
    }
    return '🌱';
  }
}