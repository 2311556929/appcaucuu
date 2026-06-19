// lib/models/sos_model.dart
// THÊM MỚI: h3Index (H3 hexagonal grid), indoorData (IPS)
import 'package:cloud_firestore/cloud_firestore.dart';
import 'indoor_location_data.dart';

// ===================== SosModel =====================
class SosModel {
  final String id;
  final String userId;
  final String userName;
  final String userPhone;
  final String userEmail;
  final double latitude;
  final double longitude;
  final String? message;
  final String targetAudience; // 'all', 'contacts'
  final bool isActive;
  final DateTime createdAt;

  // ── MỚI: H3 Hexagonal Spatial Index ─────────────────────────────────────
  /// Chỉ số tế bào H3 (hex string, resolution 8 ≈ 0.74 km²).
  /// Dùng để truy vấn Firestore theo vùng thay vì lọc toàn bộ.
  final String? h3Index;

  // ── MỚI: Dữ liệu định vị trong nhà (IPS) ─────────────────────────────────
  /// null nếu người dùng ở ngoài trời.
  final IndoorLocationData? indoorData;

  SosModel({
    required this.id,
    required this.userId,
    required this.userName,
    required this.userPhone,
    required this.userEmail,
    required this.latitude,
    required this.longitude,
    this.message,
    this.targetAudience = 'all',
    this.isActive = true,
    required this.createdAt,
    this.h3Index,
    this.indoorData,
  });

  factory SosModel.fromMap(Map<String, dynamic> map, String docId) {
    return SosModel(
      id: docId,
      userId: map['userId'] ?? '',
      userName: map['userName'] ?? '',
      userPhone: map['userPhone'] ?? '',
      userEmail: map['userEmail'] ?? '',
      latitude: (map['latitude'] as num?)?.toDouble() ?? 0,
      longitude: (map['longitude'] as num?)?.toDouble() ?? 0,
      message: map['message'],
      targetAudience: map['targetAudience'] ?? 'all',
      isActive: map['isActive'] ?? true,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      // ── MỚI ──
      h3Index: map['h3Index'],
      indoorData: map['indoorData'] != null
          ? IndoorLocationData.fromMap(
          Map<String, dynamic>.from(map['indoorData']))
          : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'userName': userName,
      'userPhone': userPhone,
      'userEmail': userEmail,
      'latitude': latitude,
      'longitude': longitude,
      'message': message,
      'targetAudience': targetAudience,
      'isActive': isActive,
      'createdAt': Timestamp.fromDate(createdAt),
      // ── MỚI ──
      if (h3Index != null) 'h3Index': h3Index,
      if (indoorData != null) 'indoorData': indoorData!.toMap(),
    };
  }

  /// Getter tiện lợi: vị trí hiển thị cho UI
  String get locationSummary {
    if (indoorData != null &&
        indoorData!.environment != IndoorEnvironment.outdoor) {
      return indoorData!.summaryText;
    }
    return 'Ngoài trời (${latitude.toStringAsFixed(5)}, '
        '${longitude.toStringAsFixed(5)})';
  }
}

// ===================== ChatMessage (dùng cho AI chat) =====================
class ChatMessage {
  final String text;
  final bool isUser;
  final DateTime timestamp;

  final bool isVoice;
  final bool isAction;
  final String? actionType;

  ChatMessage({
    required this.text,
    required this.isUser,
    required this.timestamp,
    this.isVoice = false,
    this.isAction = false,
    this.actionType,
  });
}

// ===================== Agency (dùng cho bản đồ cơ quan) =====================
class Agency {
  final String name;
  final String address;
  final String phone;
  final double latitude;
  final double longitude;
  final String type; // 'police', 'fire', 'hospital'

  Agency({
    required this.name,
    required this.address,
    required this.phone,
    required this.latitude,
    required this.longitude,
    required this.type,
  });
}

// FIX: NotificationModel đã bị XÓA ở đây vì TRÙNG với models.dart
// Dùng NotificationModel từ models.dart