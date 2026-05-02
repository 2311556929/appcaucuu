// lib/models/sos_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';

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
    };
  }
}

// ===================== ChatMessage (dùng cho AI chat) =====================
class ChatMessage {
  final String text;
  final bool isUser;
  final DateTime timestamp;

  ChatMessage({
    required this.text,
    required this.isUser,
    required this.timestamp,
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