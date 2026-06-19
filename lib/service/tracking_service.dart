// lib/service/tracking_service.dart
// LỚP 3: Giám sát lộ trình Real-time & Cơ chế "Hộp đen" (Blackbox Logging)
// Chức năng:
//   - Stream GPS liên tục của cả Nạn nhân & Người cứu hộ lên Firestore
//   - Phát hiện lộ trình bất thường (đi sai hướng, đứng yên đột ngột)
//   - Gửi cảnh báo đỏ về Admin khi phát hiện bất thường
//   - Tự động kích hoạt ghi âm ngầm & lưu trữ bằng chứng lên Cloud Storage

import 'dart:async';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:geolocator/geolocator.dart';
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';

/// Loại cảnh báo lộ trình
enum TrackingAlert {
  offRoute,        // Đi lệch khỏi hướng đến nạn nhân
  stoppedSuddenly, // Dừng đột ngột giữa đường
  speedAnomaly,    // Tốc độ bất thường
  deviceOffline,   // Thiết bị mất kết nối
}

/// Một điểm GPS trong log lộ trình
class TrackingPoint {
  final double latitude;
  final double longitude;
  final double? speed;         // m/s
  final double? accuracy;
  final DateTime timestamp;

  TrackingPoint({
    required this.latitude,
    required this.longitude,
    this.speed,
    this.accuracy,
    required this.timestamp,
  });

  Map<String, dynamic> toMap() => {
    'latitude': latitude,
    'longitude': longitude,
    'speed': speed,
    'accuracy': accuracy,
    'timestamp': Timestamp.fromDate(timestamp),
  };
}

class TrackingService {
  static TrackingService? _instance;
  static TrackingService get instance =>
      _instance ??= TrackingService._();
  TrackingService._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final AudioRecorder _recorder = AudioRecorder();

  StreamSubscription<Position>? _locationSub;
  Timer? _offlineTimer;
  String? _activeSessionId;
  String? _activeUserId;
  String? _activeRole; // 'rescuer' | 'victim'

  // ─────────────────────────────────────────────────────────────────────────
  // CÁC BIẾN QUẢN LÝ TRẠNG THÁI THUẬT TOÁN KIỂM TRA BẤT THƯỜNG (TÀI LIỆU 5f)
  // ─────────────────────────────────────────────────────────────────────────
  double? _victimLat;
  double? _victimLng;
  double? _lastLat;
  double? _lastLng;
  double? _lastDistanceToVictim;
  int _offRouteCount = 0;
  DateTime? _lastMovedTime;

  // ─────────────────────────────────────────────────────────────────────────
  // ADAPTIVE ML: Ngưỡng động học từ lịch sử di chuyển (giảm cảnh báo nhầm)
  // ─────────────────────────────────────────────────────────────────────────
  // Ngưỡng cơ sở cấu hình hệ thống
  static const int _baseStoppedThresholdSeconds = 180;
  static const double _baseMaxAllowedSpeed = 50.0;      // m/s

  // Window dữ liệu học (rolling buffer 20 điểm GPS gần nhất)
  final List<double> _speedHistory = [];
  final List<double> _distanceDeltaHistory = [];
  static const int _mlWindowSize = 20;
  static const int _mlMinSamples = 5; // cần ít nhất 5 mẫu trước khi adaptive

  // Ngưỡng động (được cập nhật bởi ML)
  double _adaptiveMaxSpeed = _baseMaxAllowedSpeed;
  int _adaptiveStoppedThreshold = _baseStoppedThresholdSeconds;
  int _falseAlertSuppressCount = 0; // bộ đếm hấp thụ cảnh báo nhầm

  // ─────────────────────────────────────────────
  // BẮT ĐẦU THEO DÕI LOGIC LỚP 3
  // ─────────────────────────────────────────────

  /// Gọi ngay khi OTP được xác nhận thành công.
  Future<void> startTracking({
    required String sessionId,
    required String userId,
    required String role,
    required double victimLatitude,  // Nhận tọa độ Lat của nạn nhân
    required double victimLongitude, // Nhận tọa độ Lng của nạn nhân
    required double longitude,
  }) async {
    if (_locationSub != null) return; // Tránh khởi tạo lặp nếu luồng đang chạy

    _activeSessionId = sessionId;
    _activeUserId = userId;
    _activeRole = role;

    // Thiết lập dữ liệu định vị mục tiêu cho thuật toán
    _victimLat = victimLatitude;
    _victimLng = victimLongitude;
    _lastDistanceToVictim = null;
    _offRouteCount = 0;
    _lastMovedTime = null;
    _lastLat = null;
    _lastLng = null;

    // Reset bộ nhớ ML adaptive khi bắt đầu phiên mới
    _speedHistory.clear();
    _distanceDeltaHistory.clear();
    _adaptiveMaxSpeed = _baseMaxAllowedSpeed;
    _adaptiveStoppedThreshold = _baseStoppedThresholdSeconds;
    _falseAlertSuppressCount = 0;

    // Kích hoạt cơ chế Hộp đen ghi âm ngầm bảo mật nếu vai trò là Nạn nhân
    if (role == 'victim') {
      await _startBlackboxRecording(sessionId);
    }

    // Thiết lập cấu hình quét sóng định vị Realtime vệ tinh GPS (5 giây hoặc di chuyển trên 5m)
    _locationSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5,
        timeLimit: Duration(seconds: 5),
      ),
    ).listen((position) async {
      final point = TrackingPoint(
        latitude: position.latitude,
        longitude: position.longitude,
        speed: position.speed,
        accuracy: position.accuracy,
        timestamp: DateTime.now(),
      );

      // 1. Đồng bộ tọa độ tức thời lên Firestore Realtime Database đám mây
      await _logTrackingPoint(sessionId, userId, role, point);

      // 2. Chạy thuật toán quét dữ liệu bất thường (Chỉ áp dụng đo lường cho hành trình của Người cứu hộ)
      if (role == 'rescuer' && _victimLat != null && _victimLng != null) {
        await _checkAnomalies(
          sessionId: sessionId,
          current: point,
          victimLat: _victimLat!,
          victimLng: _victimLng!,
        );
      }

      // 3. Reset đồng hồ kiểm tra trạng thái mất sóng ngoại tuyến (Offline Detector)
      _resetOfflineTimer(sessionId, userId, role);
    });
  }

  // ─────────────────────────────────────────────
  // GHI ĐIỂM GPS LÊN FIRESTORE (REALTIME VÀ HỘP ĐEN)
  // ─────────────────────────────────────────────

  Future<void> _logTrackingPoint(
      String sessionId,
      String userId,
      String role,
      TrackingPoint point,
      ) async {
    final batch = _db.batch();

    // Cập nhật vị trí hiện tại phục vụ hiển thị Bản đồ Web Admin Dashboard
    final trackingRef = _db
        .collection('rescue_sessions')
        .doc(sessionId)
        .collection('tracking')
        .doc(role);

    batch.set(trackingRef, {
      'userId': userId,
      'role': role,
      'currentLat': point.latitude,
      'currentLng': point.longitude,
      'speed': point.speed,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    // Lưu điểm vào lịch sử hành trình không thể xóa (Blackbox Logs) làm chứng cứ pháp lý
    final logRef = _db
        .collection('rescue_sessions')
        .doc(sessionId)
        .collection('tracking')
        .doc(role)
        .collection('log')
        .doc();

    batch.set(logRef, point.toMap());

    await batch.commit();
  }

  // ─────────────────────────────────────────────
  // ML: CẬP NHẬT NGƯỠNG THÍCH ỨNG TỪ DỮ LIỆU THỰC TẾ
  // Dùng thống kê rolling-window (mean + 2σ) để ước lượng ngưỡng bình thường
  // Mục tiêu: giảm tỷ lệ cảnh báo nhầm (false positive)
  // ─────────────────────────────────────────────
  void _updateAdaptiveThresholds(double currentSpeed, double distanceDelta) {
    // Ghi lại lịch sử trong rolling buffer
    if (currentSpeed >= 0) {
      _speedHistory.add(currentSpeed);
      if (_speedHistory.length > _mlWindowSize) _speedHistory.removeAt(0);
    }
    if (distanceDelta >= 0) {
      _distanceDeltaHistory.add(distanceDelta);
      if (_distanceDeltaHistory.length > _mlWindowSize) _distanceDeltaHistory.removeAt(0);
    }

    // Chỉ cập nhật khi đã đủ mẫu
    if (_speedHistory.length < _mlMinSamples) return;

    // Tính mean và standard deviation của tốc độ quan sát được
    final speedMean = _speedHistory.reduce((a, b) => a + b) / _speedHistory.length;
    final speedVariance = _speedHistory
        .map((s) => (s - speedMean) * (s - speedMean))
        .reduce((a, b) => a + b) / _speedHistory.length;
    final speedStd = speedVariance > 0 ? speedVariance : 0.0;

    // Ngưỡng thích ứng = max(base, mean + 2σ) để bao phủ hành vi bình thường
    // Giới hạn trên: 80 m/s (~288 km/h) để không bỏ sót anomaly thực sự
    final adaptiveSpeed = speedMean + 2 * (speedStd as double);
    _adaptiveMaxSpeed = adaptiveSpeed.clamp(
      _baseMaxAllowedSpeed * 0.8,  // Không thấp hơn 80% ngưỡng gốc
      80.0,                         // Giới hạn trên tuyệt đối
    );

    // Điều chỉnh ngưỡng đứng yên dựa vào tốc độ di chuyển trung bình:
    // Người di chuyển chậm (đi bộ) → cần ngưỡng đứng yên dài hơn để tránh nhầm
    if (speedMean < 1.5) {
      // Đi bộ / di chuyển chậm → cho phép đứng yên lâu hơn (5 phút)
      _adaptiveStoppedThreshold = 300;
    } else if (speedMean < 5.0) {
      // Tốc độ trung bình → ngưỡng gốc (3 phút)
      _adaptiveStoppedThreshold = _baseStoppedThresholdSeconds;
    } else {
      // Di chuyển nhanh (xe máy / ô tô) → ngưỡng ngắn hơn (2 phút)
      _adaptiveStoppedThreshold = 120;
    }
  }

  // ─────────────────────────────────────────────
  // THUẬT TOÁN PHÁT HIỆN LỘ TRÌNH BẤT THƯỜNG (CHỈ CHẠY CHO RESCUER)
  // Phiên bản ML: dùng ngưỡng thích ứng để giảm cảnh báo nhầm
  // ─────────────────────────────────────────────

  Future<void> _checkAnomalies({
    required String sessionId,
    required TrackingPoint current,
    required double victimLat,
    required double victimLng,
  }) async {

    // Cập nhật ngưỡng thích ứng trước khi kiểm tra
    double distanceDelta = 0.0;
    if (_lastLat != null && _lastLng != null) {
      distanceDelta = Geolocator.distanceBetween(
          current.latitude, current.longitude, _lastLat!, _lastLng!);
    }
    _updateAdaptiveThresholds(current.speed ?? 0, distanceDelta);

    // Thuật toán 1: Kiểm tra vận tốc bất thường (dùng ngưỡng thích ứng)
    if ((current.speed ?? 0) > _adaptiveMaxSpeed) {
      // Chỉ kích hoạt nếu giá trị vượt ngưỡng đáng kể (> 20% trên ngưỡng)
      // để lọc bỏ spike GPS tức thời (false positive phổ biến nhất)
      if ((current.speed ?? 0) > _adaptiveMaxSpeed * 1.2) {
        await _triggerAlert(
          sessionId: sessionId,
          alert: TrackingAlert.speedAnomaly,
          detail: 'Người cứu hộ di chuyển bất thường: ${(current.speed! * 3.6).toStringAsFixed(1)} km/h (ngưỡng thích ứng: ${(_adaptiveMaxSpeed * 3.6).toStringAsFixed(0)} km/h)',
        );
      }
    }

    // Tính toán khoảng cách tức thời đến nạn nhân
    double currentDistanceToVictim = Geolocator.distanceBetween(
      current.latitude,
      current.longitude,
      victimLat,
      victimLng,
    );

    // Thuật toán 2: Phát hiện DỪNG ĐỘT NGỘT (dùng ngưỡng thích ứng)
    if (_lastLat != null && _lastLng != null) {
      double deltaMoved = Geolocator.distanceBetween(
        current.latitude,
        current.longitude,
        _lastLat!,
        _lastLng!,
      );

      if (deltaMoved < 5.0) {
        _lastMovedTime ??= DateTime.now();
        final stoppedDurationSeconds = DateTime.now().difference(_lastMovedTime!).inSeconds;

        // Dùng ngưỡng thích ứng thay vì giá trị cố định
        if (stoppedDurationSeconds >= _adaptiveStoppedThreshold && currentDistanceToVictim > 50.0) {
          await _triggerAlert(
            sessionId: sessionId,
            alert: TrackingAlert.stoppedSuddenly,
            detail: 'Người cứu hộ đứng yên quá ${_adaptiveStoppedThreshold ~/ 60} phút khi chưa tiếp cận được nạn nhân.',
          );
          _lastMovedTime = DateTime.now();
        }
      } else {
        _lastMovedTime = null;
      }
    }

    // Thuật toán 3: Phát hiện ĐI SAI HƯỚNG với bộ lọc nhiễu ML
    // (cần liên tiếp 4 chu kỳ thay vì 3 khi tốc độ thấp để tránh nhầm GPS drift)
    if (_lastDistanceToVictim != null) {
      if (currentDistanceToVictim > _lastDistanceToVictim!) {
        _offRouteCount++;

        // Ngưỡng linh hoạt: tốc độ thấp cần thêm 1 chu kỳ xác nhận
        final offRouteThreshold = (_speedHistory.isNotEmpty &&
            _speedHistory.last < 1.0) ? 4 : 3;

        if (_offRouteCount >= offRouteThreshold) {
          await _triggerAlert(
            sessionId: sessionId,
            alert: TrackingAlert.offRoute,
            detail: 'Cảnh báo: Người cứu hộ di chuyển sai hướng, khoảng cách đến vị trí nạn nhân liên tục tăng.',
          );
          _offRouteCount = 0;
        }
      } else {
        _offRouteCount = 0;
      }
    }

    _lastLat = current.latitude;
    _lastLng = current.longitude;
    _lastDistanceToVictim = currentDistanceToVictim;
  }

  // ─────────────────────────────────────────────
  // GỬI TÍN HIỆU CẢNH BÁO ĐỎ VỀ WEB ADMIN TRUNG TÂM
  // ─────────────────────────────────────────────

  Future<void> _triggerAlert({
    required String sessionId,
    required TrackingAlert alert,
    required String detail,
  }) async {
    await _db.collection('admin_alerts').add({
      'sessionId': sessionId,
      'alertType': alert.name,
      'detail': detail,
      'severity': 'red',          // Đánh dấu mức độ nghiêm trọng màu Đỏ hiển thị Web Admin
      'resolved': false,
      'createdAt': FieldValue.serverTimestamp(),
    });

    // Đồng bộ trạng thái tức thời lên session để thông báo hệ thống nhấp nháy khẩn cấp
    await _db
        .collection('rescue_sessions')
        .doc(sessionId)
        .update({
      'hasAlert': true,
      'lastAlertType': alert.name,
      'lastAlertAt': FieldValue.serverTimestamp(),
    });
  }

  // ─────────────────────────────────────────────
  // ĐỒNG HỒ KIỂM TRA THIẾT BỊ MẤT MẠNG ĐỘT NGỘT (OFFLINE)
  // ─────────────────────────────────────────────

  void _resetOfflineTimer(
      String sessionId, String userId, String role) {
    _offlineTimer?.cancel();
    _offlineTimer = Timer(const Duration(minutes: 3), () async {
      // Sau 3 phút liên tục không ghi nhận được bất kỳ tín hiệu GPS nào gửi lên -> Báo động mất sóng
      await _triggerAlert(
        sessionId: sessionId,
        alert: TrackingAlert.deviceOffline,
        detail: 'Hệ thống mất kết nối tín hiệu vệ tinh GPS từ thiết bị của $role (UID: $userId).',
      );
    });
  }

  // ─────────────────────────────────────────────
  // CƠ CHẾ GHI ÂM NGẦM HỘP ĐEN (BLACKBOX AUDIO)
  // ─────────────────────────────────────────────

  Future<void> _startBlackboxRecording(String sessionId) async {
    try {
      if (!await _recorder.hasPermission()) return;

      final dir = await getTemporaryDirectory();
      final filePath =
          '${dir.path}/blackbox_${sessionId}_${DateTime.now().millisecondsSinceEpoch}.m4a';

      await _recorder.start(
        RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 64000, // Tiêu chuẩn 64kbps tối ưu băng thông di động, âm thanh rõ thoại
          sampleRate: 22050,
        ),
        path: filePath,
      );

      await _db
          .collection('rescue_sessions')
          .doc(sessionId)
          .update({'blackboxLocalPath': filePath});
    } catch (e) {
      print('Lỗi kích hoạt ghi âm hộp đen nền: $e');
    }
  }

  /// Tự động đóng luồng âm thanh và đồng bộ bằng chứng bảo vệ dữ liệu lên Cloud Storage đám mây
  Future<String?> stopBlackboxAndUpload(String sessionId) async {
    try {
      final path = await _recorder.stop();
      if (path == null) return null;

      final file = File(path);
      if (!file.existsSync()) return null;

      final ref = _storage.ref(
        'blackbox/$sessionId/recording_${DateTime.now().millisecondsSinceEpoch}.m4a',
      );

      final metadata = SettableMetadata(
        customMetadata: {
          'sessionId': sessionId,
          'type': 'blackbox_evidence',
          'encrypted': 'true',
        },
      );

      await ref.putFile(file, metadata);
      final url = await ref.getDownloadURL();

      await _db
          .collection('rescue_sessions')
          .doc(sessionId)
          .update({
        'blackboxUrl': url,
        'blackboxUploadedAt': FieldValue.serverTimestamp()
      });

      await file.delete(); // Xóa sạch bộ nhớ đệm thiết bị tránh tốn dung lượng máy
      return url;
    } catch (e) {
      print('Lỗi đồng bộ dữ liệu bằng chứng ghi âm đám mây: $e');
      return null;
    }
  }

  // ─────────────────────────────────────────────
  // DỪNG GIÁM SÁT VÀ KẾT THÚC PHIÊN HỘP ĐEN
  // ─────────────────────────────────────────────

  Future<void> stopTracking() async {
    _locationSub?.cancel();
    _offlineTimer?.cancel();

    if (_activeSessionId != null) {
      await stopBlackboxAndUpload(_activeSessionId!);
    }

    _locationSub = null;
    _offlineTimer = null;
    _activeSessionId = null;
    _activeUserId = null;
    _activeRole = null;
    _lastMovedTime = null;
    _lastLat = null;
    _lastLng = null;
    _lastDistanceToVictim = null;
    _offRouteCount = 0;
    _victimLat = null;
    _victimLng = null;
  }

  // ─────────────────────────────────────────────
  // STREAM REALTIME KẾT NỐI ĐỒNG BỘ WEB ADMIN
  // ─────────────────────────────────────────────

  Stream<Map<String, dynamic>?> watchRescuerPosition(String sessionId) {
    return _db
        .collection('rescue_sessions')
        .doc(sessionId)
        .collection('tracking')
        .doc('rescuer')
        .snapshots()
        .map((snap) => snap.data());
  }

  Stream<List<Map<String, dynamic>>> watchActiveAlerts() {
    return _db
        .collection('admin_alerts')
        .where('resolved', isEqualTo: false)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) =>
        snap.docs.map((d) => {...d.data(), 'id': d.id}).toList());
  }

  Future<void> resolveAlert(String alertId) async {
    await _db
        .collection('admin_alerts')
        .doc(alertId)
        .update({'resolved': true, 'resolvedAt': FieldValue.serverTimestamp()});
  }
}