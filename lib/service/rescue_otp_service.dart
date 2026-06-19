// lib/service/rescue_otp_service.dart
// LỚP 2: Giao thức "Bắt tay bảo mật" (Security Handshake) & Mã OTP cứu hộ
// Chức năng:
//   - Tạo OTP ngẫu nhiên 1 lần khi "Anh hùng" nhận ca cứu hộ
//   - Gửi OTP đến cả Nạn nhân & Người cứu hộ qua FCM
//   - Xác thực OTP khi 2 bên gặp mặt → chính thức bắt đầu ca cứu hộ
//   - OTP hết hạn sau 10 phút để bảo mật

import 'dart:math';
import 'package:appcaucuu/service/tracking_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

/// Trạng thái của một phiên cứu hộ
enum RescueSessionStatus {
  waiting,    // Đang chờ xác thực OTP
  confirmed,  // OTP đã khớp → ca cứu hộ bắt đầu
  completed,  // Ca cứu hộ hoàn thành
  cancelled,  // Đã huỷ
  expired,    // OTP hết hạn
}

/// Model cho một phiên cứu hộ
class RescueSession {
  final String id;
  final String emergencyId;
  final String victimId;          // userId nạn nhân
  final String rescuerId;         // userId người cứu hộ
  final String otpCode;           // Mã OTP 6 chữ số
  final DateTime expiresAt;       // Thời điểm OTP hết hạn
  final RescueSessionStatus status;
  final DateTime createdAt;
  final DateTime? confirmedAt;

  RescueSession({
    required this.id,
    required this.emergencyId,
    required this.victimId,
    required this.rescuerId,
    required this.otpCode,
    required this.expiresAt,
    required this.status,
    required this.createdAt,
    this.confirmedAt,
  });

  factory RescueSession.fromMap(Map<String, dynamic> map, String docId) {
    return RescueSession(
      id: docId,
      emergencyId: map['emergencyId'] ?? '',
      victimId: map['victimId'] ?? '',
      rescuerId: map['rescuerId'] ?? '',
      otpCode: map['otpCode'] ?? '',
      expiresAt:
      (map['expiresAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      status: RescueSessionStatus.values.firstWhere(
            (e) => e.name == map['status'],
        orElse: () => RescueSessionStatus.waiting,
      ),
      createdAt:
      (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      confirmedAt: (map['confirmedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() => {
    'emergencyId': emergencyId,
    'victimId': victimId,
    'rescuerId': rescuerId,
    'otpCode': otpCode,
    'expiresAt': Timestamp.fromDate(expiresAt),
    'status': status.name,
    'createdAt': FieldValue.serverTimestamp(),
    'confirmedAt':
    confirmedAt != null ? Timestamp.fromDate(confirmedAt!) : null,
  };

  bool get isExpired => DateTime.now().isAfter(expiresAt);
}

class RescueOtpService {
  static RescueOtpService? _instance;
  static RescueOtpService get instance =>
      _instance ??= RescueOtpService._();
  RescueOtpService._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final Random _random = Random.secure();

  // ─────────────────────────────────────────────
  // TẠO OTP 6 CHỮ SỐ NGẪU NHIÊN
  // ─────────────────────────────────────────────
  String _generateOtp() {
    return (_random.nextInt(900000) + 100000).toString(); // 100000–999999
  }

  // ─────────────────────────────────────────────
  // KHỞI TẠO PHIÊN CỨU HỘ + GỬI OTP
  // ─────────────────────────────────────────────

  /// Gọi khi "Anh hùng" nhấn "Tôi sẽ đến cứu".
  /// Tạo OTP, lưu Firestore, gửi FCM cho cả 2 bên.
  Future<RescueSession?> initiateRescue({
    required String emergencyId,
    required String victimId,
    required String rescuerId,
    required String victimFcmToken,
    required String rescuerFcmToken,
  }) async {
    try {
      final otp = _generateOtp();
      final now = DateTime.now();
      final session = RescueSession(
        id: '',
        emergencyId: emergencyId,
        victimId: victimId,
        rescuerId: rescuerId,
        otpCode: otp,
        expiresAt: now.add(const Duration(minutes: 10)), // Hết hạn sau 10 phút
        status: RescueSessionStatus.waiting,
        createdAt: now,
      );

      // Lưu vào Firestore
      final docRef =
      await _db.collection('rescue_sessions').add(session.toMap());

      // Gửi FCM đến nạn nhân
      await _sendOtpNotification(
        token: victimFcmToken,
        otpCode: otp,
        role: 'victim',
        sessionId: docRef.id,
      );

      // Gửi FCM đến người cứu hộ
      await _sendOtpNotification(
        token: rescuerFcmToken,
        otpCode: otp,
        role: 'rescuer',
        sessionId: docRef.id,
      );

      return RescueSession(
        id: docRef.id,
        emergencyId: emergencyId,
        victimId: victimId,
        rescuerId: rescuerId,
        otpCode: otp,
        expiresAt: session.expiresAt,
        status: RescueSessionStatus.waiting,
        createdAt: now,
      );
    } catch (e) {
      return null;
    }
  }

  // ─────────────────────────────────────────────
  // GỬI THÔNG BÁO FCM KÈM OTP
  // ─────────────────────────────────────────────

  /// Gọi Firebase Cloud Messaging để đẩy thông báo chứa OTP.
  /// Lưu ý: serverKey cần lưu an toàn ở backend (không hardcode ở client).
  Future<void> _sendOtpNotification({
    required String token,
    required String otpCode,
    required String role,        // 'victim' | 'rescuer'
    required String sessionId,
  }) async {
    // ⚠️ Trong production, gọi Cloud Function thay vì gọi FCM trực tiếp
    // để tránh lộ serverKey.
    // Đây là ví dụ minh hoạ cấu trúc payload FCM v1.
    const fcmEndpoint =
        'https://fcm.googleapis.com/fcm/send'; // legacy endpoint
    // TODO: Thay bằng OAuth2 token khi dùng FCM HTTP v1 API

    final String title = role == 'victim'
        ? '🔐 Mã xác thực người cứu hộ'
        : '🔐 Mã OTP cứu hộ của bạn';
    final String body = role == 'victim'
        ? 'Yêu cầu người cứu hộ đọc mã: $otpCode để xác nhận danh tính.'
        : 'Mã OTP của bạn là: $otpCode — Đọc cho nạn nhân nghe khi gặp mặt.';

    // Payload FCM
    final payload = {
      'to': token,
      'priority': 'high',
      'notification': {
        'title': title,
        'body': body,
        'sound': 'default',
      },
      'data': {
        'type': 'rescue_otp',
        'sessionId': sessionId,
        'otpCode': otpCode, // Hiển thị nổi bật trên app
        'role': role,
        'click_action': 'FLUTTER_NOTIFICATION_CLICK',
      },
    };

    // TODO: Thêm Authorization header với access token thực tế
    await http.post(
      Uri.parse(fcmEndpoint),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'key=YOUR_SERVER_KEY', // Thay bằng Cloud Function
      },
      body: jsonEncode(payload),
    );
  }

  // ─────────────────────────────────────────────
  // XÁC THỰC OTP KHI GẶP MẶT
  // ─────────────────────────────────────────────

  /// Người cứu hộ nhập / đọc OTP → nạn nhân xác nhận trên app.
  /// Trả về true nếu OTP khớp và chưa hết hạn.
// ─────────────────────────────────────────────
  // XÁC THỰC MÃ OTP (Bắt tay thành công)
  // ─────────────────────────────────────────────
  // FIX: Thêm tham số currentUserId, role, victimLat, victimLng để kích hoạt TrackingService
  Future<({bool success, String message})> verifyOtp({
    required String sessionId,
    required String otpCode,
    required String currentUserId, // Thêm tham số này
    required String role,          // Thêm tham số này ('rescuer' hoặc 'victim')
    required double victimLat,     // Thêm tham số này
    required double victimLng,     // Thêm tham số này
  }) async {
    try {
      final docRef = _db.collection('rescue_sessions').doc(sessionId);
      final snap = await docRef.get();

      if (!snap.exists) {
        return (success: false, message: 'Phiên cứu hộ không tồn tại.');
      }

      final session = RescueSession.fromMap(snap.data()!, snap.id);

      // 1. Kiểm tra trạng thái phiên
      if (session.status != RescueSessionStatus.waiting) {
        return (success: false, message: 'Phiên cứu hộ này không còn hiệu lực.');
      }

      // 2. Kiểm tra thời gian hết hạn
      if (DateTime.now().isAfter(session.expiresAt)) {
        await docRef.update({'status': 'expired'});
        return (success: false, message: 'Mã OTP đã hết hạn (quá 10 phút).');
      }

      // 3. Kiểm tra khớp mã OTP
      if (session.otpCode != otpCode) {
        return (success: false, message: 'Mã OTP không chính xác. Vui lòng nhập lại.');
      }

      // 4. Cập nhật trạng thái thành CONFIRMED
      await docRef.update({
        'status': 'confirmed',
        'confirmedAt': FieldValue.serverTimestamp(),
      });

      // Tạo thông báo hệ thống ngầm
      await _db.collection('notifications').add({
        'targetUid': session.victimId,
        'title': '⚡ Người cứu hộ đã đến!',
        'body': 'Mã OTP xác thực thành công. Ca cứu hộ chính thức bắt đầu.',
        'type': 'rescue_start',
        'sosId': session.emergencyId,
        'createdAt': FieldValue.serverTimestamp(),
      });

      // Kích hoạt theo dõi lộ trình realtime (Lớp 3)
      await _db
          .collection('emergencies')
          .doc(session.emergencyId)
          .update({
        'rescueSessionId': sessionId,
        'rescuerId': session.rescuerId,
        'rescueStartedAt': FieldValue.serverTimestamp(),
        'trackingActive': true,
      });

      // =========================================================================
      // ĐÂY CHÍNH LÀ NƠI THÊM ĐOẠN CODE THEO ẢNH HƯỚNG DẪN 5e
      // =========================================================================
      await TrackingService.instance.startTracking(
        sessionId: sessionId,
        userId: currentUserId,
        role: role, // Nhận vào 'rescuer' hoặc 'victim'
        victimLatitude: victimLat,    // Sửa thành victimLatitude cho khớp định nghĩa
        victimLongitude: victimLng,   // Thêm tham số longitude mục tiêu nạn nhân
        longitude: victimLng,
      );

      return (success: true, message: 'Xác thực thành công! Ca cứu hộ bắt đầu.');
    } catch (e) {
      return (success: false, message: 'Lỗi xác thực: $e');
    }
  }
  // ─────────────────────────────────────────────
  // STREAM PHIÊN CỨU HỘ (Realtime)
  // ─────────────────────────────────────────────

  Stream<RescueSession?> watchSession(String sessionId) {
    return _db
        .collection('rescue_sessions')
        .doc(sessionId)
        .snapshots()
        .map((snap) {
      if (!snap.exists) return null;
      return RescueSession.fromMap(snap.data()!, snap.id);
    });
  }

  /// Lấy phiên cứu hộ đang chờ của một ca khẩn cấp.
  Future<RescueSession?> getActiveSession(String emergencyId) async {
    final snap = await _db
        .collection('rescue_sessions')
        .where('emergencyId', isEqualTo: emergencyId)
        .where('status', isEqualTo: RescueSessionStatus.waiting.name)
        .limit(1)
        .get();
    if (snap.docs.isEmpty) return null;
    return RescueSession.fromMap(snap.docs.first.data(), snap.docs.first.id);
  }
}