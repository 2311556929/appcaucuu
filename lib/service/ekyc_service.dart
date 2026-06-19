// lib/service/ekyc_service.dart
// LỚP 1: Hệ thống xác thực danh tính nâng cao (KYC) & Định danh thiết bị
// CHẾ ĐỘ: DEMO / PROTOTYPE - KHÔNG MỞ CAMERA PHẦN CỨNG ĐỂ TRÁNH LỖI

import 'dart:convert';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

/// Trạng thái xác thực eKYC
enum KycStatus {
  notStarted,   // Chưa bắt đầu
  pending,      // Đang chờ duyệt
  verified,     // Đã xác thực
  rejected,     // Bị từ chối
}

/// Model chứa dữ liệu eKYC của user
class KycModel {
  final String userId;
  final String? cccdImageUrl;       // URL ảnh CCCD đã upload
  final String? selfieImageUrl;     // URL ảnh selfie
  final String? deviceId;           // IMEI/UUID thiết bị
  final KycStatus status;
  final String? rejectReason;
  final DateTime createdAt;
  final DateTime? verifiedAt;

  KycModel({
    required this.userId,
    this.cccdImageUrl,
    this.selfieImageUrl,
    this.deviceId,
    required this.status,
    this.rejectReason,
    required this.createdAt,
    this.verifiedAt,
  });

  factory KycModel.fromMap(Map<String, dynamic> map) {
    return KycModel(
      userId: map['userId'] ?? '',
      cccdImageUrl: map['cccdImageUrl'],
      selfieImageUrl: map['selfieImageUrl'],
      deviceId: map['deviceId'],
      status: KycStatus.values.firstWhere(
            (e) => e.name == map['status'],
        orElse: () => KycStatus.notStarted,
      ),
      rejectReason: map['rejectReason'],
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      verifiedAt: (map['verifiedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() => {
    'userId': userId,
    'cccdImageUrl': cccdImageUrl,
    'selfieImageUrl': selfieImageUrl,
    'deviceId': deviceId,
    'status': status.name,
    'rejectReason': rejectReason,
    'createdAt': FieldValue.serverTimestamp(),
    'verifiedAt':
    verifiedAt != null ? Timestamp.fromDate(verifiedAt!) : null,
  };
}

class EkycService {
  static EkycService? _instance;
  static EkycService get instance => _instance ??= EkycService._();
  EkycService._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final DeviceInfoPlugin _deviceInfo = DeviceInfoPlugin();
  final ImagePicker _picker = ImagePicker();

  // ─────────────────────────────────────────────
  // LẤY DEVICE ID (IMEI / UUID)
  // ─────────────────────────────────────────────

  Future<String?> getDeviceId() async {
    try {
      if (Platform.isAndroid) {
        final info = await _deviceInfo.androidInfo;
        return info.id;
      } else if (Platform.isIOS) {
        final info = await _deviceInfo.iosInfo;
        return info.identifierForVendor;
      }
    } catch (e) {
      return "mock_device_id_12345";
    }
    return "mock_device_id_12345";
  }

  // ─────────────────────────────────────────────
  // KIỂM TRA THIẾT BỊ BỊ BAN
  // ─────────────────────────────────────────────

  Future<bool> isDeviceBanned() async {
    final deviceId = await getDeviceId();
    if (deviceId == null) return false;

    final doc = await _db.collection('banned_devices').doc(deviceId).get();
    return doc.exists && (doc.data()?['banned'] == true);
  }

  Future<void> banDevice({
    required String deviceId,
    required String reason,
    String? relatedUserId,
  }) async {
    await _db.collection('banned_devices').doc(deviceId).set({
      'deviceId': deviceId,
      'banned': true,
      'reason': reason,
      'relatedUserId': relatedUserId,
      'bannedAt': FieldValue.serverTimestamp(),
    });
  }

  // ─────────────────────────────────────────────
  // UPLOAD ẢNH (GIỮ LẠI ĐỂ TRÁNH LỖI CẤU TRÚC)
  // ─────────────────────────────────────────────

  Future<String?> _uploadImage(File file, String path) async {
    return null;
  }

  // ─────────────────────────────────────────────
  // MOCK CAPTURE FUNCTIONS (PHỤC VỤ RUN DEMO)
  // ─────────────────────────────────────────────

  /// GIẢ LẬP: Chụp ảnh CCCD cho có luồng chạy mượt mà
  Future<String?> captureCccdImage(String userId) async {
    // Đợi 1 giây tạo hiệu ứng đang xử lý/quét ảnh như thật
    await Future.delayed(const Duration(seconds: 1));

    // Trả về trực tiếp link ảnh demo căn cước công dân chuẩn hóa trên mạng
    return "https://images.unsplash.com/photo-1554774853-aae0a22c8aa4?w=600&auto=format&fit=crop&q=80";
  }

  /// GIẢ LẬP: Chụp ảnh Selfie khuôn mặt eKYC
  Future<String?> captureSelfieImage(String userId) async {
    // Đợi 1 giây tạo hiệu ứng camera nhận diện sinh trắc học
    await Future.delayed(const Duration(seconds: 1));

    // Trả về trực tiếp link chân dung mẫu phục vụ demo
    return "https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=600&auto=format&fit=crop&q=80";
  }

  // ─────────────────────────────────────────────
  // NỘP HỒ SƠ eKYC (VẪN GHI LÊN FIRESTORE CHO WEB ADMIN DUYỆT)
  // ─────────────────────────────────────────────

  Future<bool> submitKyc({
    required String userId,
    required String cccdImageUrl,
    required String selfieImageUrl,
  }) async {
    try {
      final deviceId = await getDeviceId();
      final kyc = KycModel(
        userId: userId,
        cccdImageUrl: cccdImageUrl,
        selfieImageUrl: selfieImageUrl,
        deviceId: deviceId,
        status: KycStatus.pending,
        createdAt: DateTime.now(),
      );

      // Đẩy thông tin lên Firestore bình thường để hệ thống ghi nhận trạng thái pending
      await _db.collection('kyc').doc(userId).set(kyc.toMap());

      if (deviceId != null) {
        await _db.collection('device_users').doc(deviceId).set({
          'deviceId': deviceId,
          'userId': userId,
          'linkedAt': FieldValue.serverTimestamp(),
        });
      }

      return true;
    } catch (e) {
      return false;
    }
  }

  // ─────────────────────────────────────────────
  // LẤY TRẠNG THÁI KYC
  // ─────────────────────────────────────────────

  Future<KycModel?> getKycStatus(String userId) async {
    final doc = await _db.collection('kyc').doc(userId).get();
    if (!doc.exists) return null;
    return KycModel.fromMap(doc.data()!);
  }

  Stream<KycModel?> watchKycStatus(String userId) {
    return _db.collection('kyc').doc(userId).snapshots().map((snap) {
      if (!snap.exists) return null;
      return KycModel.fromMap(snap.data()!);
    });
  }

  // ─────────────────────────────────────────────
  // DUYỆT / TỪ CHỐI KYC (Admin)
  // ─────────────────────────────────────────────

  Future<void> approveKyc(String userId) async {
    await _db.collection('kyc').doc(userId).update({
      'status': KycStatus.verified.name,
      'verifiedAt': FieldValue.serverTimestamp(),
    });
    await _db.collection('users').doc(userId).update({'isVerified': true});
  }

  Future<void> rejectKyc(String userId, String reason) async {
    await _db.collection('kyc').doc(userId).update({
      'status': KycStatus.rejected.name,
      'rejectReason': reason,
    });
  }
}