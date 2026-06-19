// lib/models/user_model.dart
// THÊM MỚI: h3Index để lưu vị trí H3 của người dùng
import 'package:cloud_firestore/cloud_firestore.dart';

class UserModel {
  final String uid;
  final String fullName;
  final String email;
  final String phoneNumber;
  final String? photoUrl;
  final double? latitude;
  final double? longitude;
  final String? fcmToken;
  final DateTime? createdAt;
  final List<String> relativeIds;

  // ── MỚI: H3 Index ────────────────────────────────────────────────────────
  /// H3 cell index (hex string, resolution 7 ≈ 5 km²) – lưu cùng lat/lng.
  /// FirestoreService dùng field này cho truy vấn whereIn thay vì tải all.
  /// Ví dụ giá trị: '87776d56affffff' (TP.HCM, res 7)
  final String? h3Index;

  UserModel({
    required this.uid,
    required this.fullName,
    required this.email,
    required this.phoneNumber,
    this.photoUrl,
    this.latitude,
    this.longitude,
    this.fcmToken,
    this.createdAt,
    this.relativeIds = const [],
    this.h3Index,
  });

  // Giữ nguyên các getter hiện có
  String get name => fullName;

  String get initials {
    final parts = fullName.trim().split(' ');
    if (parts.length >= 2) {
      return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
    } else if (parts.isNotEmpty && parts.first.isNotEmpty) {
      return parts.first[0].toUpperCase();
    }
    return '?';
  }

  factory UserModel.fromMap(Map<String, dynamic> map, [String? docId]) {
    return UserModel(
      uid: docId ?? map['uid'] ?? '',
      fullName: map['fullName'] ?? '',
      email: map['email'] ?? '',
      phoneNumber: map['phoneNumber'] ?? '',
      photoUrl: map['photoUrl'],
      latitude: (map['latitude'] as num?)?.toDouble(),
      longitude: (map['longitude'] as num?)?.toDouble(),
      fcmToken: map['fcmToken'],
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
      relativeIds: List<String>.from(map['relativeIds'] ?? []),
      // ── MỚI ──
      h3Index: map['h3Index'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'fullName': fullName,
      'email': email,
      'phoneNumber': phoneNumber,
      'photoUrl': photoUrl,
      'latitude': latitude,
      'longitude': longitude,
      'fcmToken': fcmToken,
      'createdAt': createdAt != null
          ? Timestamp.fromDate(createdAt!)
          : FieldValue.serverTimestamp(),
      'relativeIds': relativeIds,
      // ── MỚI ──
      if (h3Index != null) 'h3Index': h3Index,
    };
  }

  UserModel copyWith({
    String? uid,
    String? fullName,
    String? email,
    String? phoneNumber,
    String? photoUrl,
    double? latitude,
    double? longitude,
    String? fcmToken,
    DateTime? createdAt,
    List<String>? relativeIds,
    String? h3Index,
  }) {
    return UserModel(
      uid: uid ?? this.uid,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      photoUrl: photoUrl ?? this.photoUrl,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      fcmToken: fcmToken ?? this.fcmToken,
      createdAt: createdAt ?? this.createdAt,
      relativeIds: relativeIds ?? this.relativeIds,
      h3Index: h3Index ?? this.h3Index,
    );
  }
}