import 'package:cloud_firestore/cloud_firestore.dart';

enum EmergencyTarget { all, relatives }
enum EmergencyStatus { active, cancelled, resolved }

class EmergencyModel {
  final String id;
  final String userId;
  final String userName;
  final String userPhone;
  final String userEmail;
  final double latitude;
  final double longitude;
  final String message;
  final EmergencyTarget target;
  final EmergencyStatus status;
  final DateTime createdAt;
  final List<String>? targetRelativeIds;

  EmergencyModel({
    required this.id,
    required this.userId,
    required this.userName,
    required this.userPhone,
    required this.userEmail,
    required this.latitude,
    required this.longitude,
    required this.message,
    required this.target,
    required this.status,
    required this.createdAt,
    this.targetRelativeIds,
  });

  factory EmergencyModel.fromMap(Map<String, dynamic> map, String id) {
    return EmergencyModel(
      id: id,
      userId: map['userId'] ?? '',
      userName: map['userName'] ?? '',
      userPhone: map['userPhone'] ?? '',
      userEmail: map['userEmail'] ?? '',
      latitude: (map['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (map['longitude'] as num?)?.toDouble() ?? 0.0,
      message: map['message'] ?? '',
      target: EmergencyTarget.values.firstWhere(
            (e) => e.name == map['target'],
        orElse: () => EmergencyTarget.all,
      ),
      status: EmergencyStatus.values.firstWhere(
            (e) => e.name == map['status'],
        orElse: () => EmergencyStatus.active,
      ),
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      targetRelativeIds: map['targetRelativeIds'] != null
          ? List<String>.from(map['targetRelativeIds'])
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
      'target': target.name,
      'status': status.name,
      'createdAt': FieldValue.serverTimestamp(),
      'targetRelativeIds': targetRelativeIds,
    };
  }
}

class NotificationModel {
  final String id;
  final String title;
  final String body;
  final String type;
  final String? emergencyId;
  final String? senderId;
  final bool isRead;
  final DateTime createdAt;
  final Map<String, dynamic>? extra;

  NotificationModel({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    this.emergencyId,
    this.senderId,
    required this.isRead,
    required this.createdAt,
    this.extra,
  });

  factory NotificationModel.fromMap(Map<String, dynamic> map, String id) {
    return NotificationModel(
      id: id,
      title: map['title'] ?? '',
      body: map['body'] ?? '',
      type: map['type'] ?? 'general',
      emergencyId: map['emergencyId'],
      senderId: map['senderId'],
      isRead: map['isRead'] ?? false,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      extra: map['extra'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'body': body,
      'type': type,
      'emergencyId': emergencyId,
      'senderId': senderId,
      'isRead': isRead,
      'createdAt': FieldValue.serverTimestamp(),
      'extra': extra,
    };
  }
}

class RelativeModel {
  final String id;
  final String name;
  final String phoneNumber;
  final String? userId; // if they have an account in the app
  final DateTime addedAt;

  RelativeModel({
    required this.id,
    required this.name,
    required this.phoneNumber,
    this.userId,
    required this.addedAt,
  });

  factory RelativeModel.fromMap(Map<String, dynamic> map, String id) {
    return RelativeModel(
      id: id,
      name: map['name'] ?? '',
      phoneNumber: map['phoneNumber'] ?? '',
      userId: map['userId'],
      addedAt: (map['addedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'phoneNumber': phoneNumber,
      'userId': userId,
      'addedAt': FieldValue.serverTimestamp(),
    };
  }
}

class AgencyModel {
  final String name;
  final String phone;
  final String address;
  final double latitude;
  final double longitude;
  final String type; // police, fire, medical
  final double? distance;

  AgencyModel({
    required this.name,
    required this.phone,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.type,
    this.distance,
  });

  factory AgencyModel.fromMap(Map<String, dynamic> map) {
    return AgencyModel(
      name: map['name'] ?? '',
      phone: map['phone'] ?? '',
      address: map['address'] ?? '',
      latitude: (map['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (map['longitude'] as num?)?.toDouble() ?? 0.0,
      type: map['type'] ?? 'police',
      distance: (map['distance'] as num?)?.toDouble(),
    );
  }
}