// lib/service/offline_sos_service.dart
// TÍNH NĂNG MỚI: Chế độ Offline — Lưu SOS cục bộ và tự động đồng bộ khi có kết nối
// Quan trọng cho vùng mất sóng: thung lũng, vùng hẻo lánh, hầm ngầm...

import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/sos_model.dart';

// ─────────────────────────────────────────────────────────────────────────────
// OfflineSosService — Singleton quản lý SOS ngoại tuyến
// ─────────────────────────────────────────────────────────────────────────────
class OfflineSosService {
  static OfflineSosService? _instance;
  static OfflineSosService get instance =>
      _instance ??= OfflineSosService._();
  OfflineSosService._();

  // Key lưu trong SharedPreferences
  static const String _kPendingKey = 'offline_pending_sos';

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // Stream subscription theo dõi thay đổi kết nối
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  bool _isSyncing = false;

  // ValueNotifier để UI có thể lắng nghe trạng thái offline / pending
  final ValueNotifier<bool> isOffline = ValueNotifier<bool>(false);
  final ValueNotifier<int> pendingCount = ValueNotifier<int>(0);

  // ─────────────────────────────────────────────
  // KHỞI ĐỘNG: gọi trong main() sau Firebase.initializeApp()
  // ─────────────────────────────────────────────
  Future<void> initialize() async {
    // Cập nhật trạng thái kết nối ban đầu
    final current = await Connectivity().checkConnectivity();
    _updateOfflineState(current);

    // Đọc số lượng SOS đang pending từ local storage
    await _refreshPendingCount();

    // Lắng nghe thay đổi kết nối
    _connectivitySub?.cancel();
    _connectivitySub =
        Connectivity().onConnectivityChanged.listen((results) async {
          _updateOfflineState(results);
          final hasNet = results.any((r) => r != ConnectivityResult.none);
          if (hasNet) {
            // Có mạng trở lại → đồng bộ ngay
            await syncPendingSos();
          }
        });
  }

  void _updateOfflineState(List<ConnectivityResult> results) {
    final offline = results.every((r) => r == ConnectivityResult.none);
    isOffline.value = offline;
  }

  void _updateOfflineState1(ConnectivityResult result) {
    isOffline.value = result == ConnectivityResult.none;
  }

  /// Kiểm tra nhanh trạng thái kết nối hiện tại
  Future<bool> hasInternetConnection() async {
    try {
      final results = await Connectivity().checkConnectivity();
      return results.any((r) => r != ConnectivityResult.none);
    } catch (_) {
      return false; // Coi như offline nếu lỗi
    }
  }

  // ─────────────────────────────────────────────
  // LƯU SOS VÀO BỘ NHỚ CỤC BỘ (KHI MẤT MẠNG)
  // ─────────────────────────────────────────────
  Future<String> saveOfflineSos(SosModel sos) async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // Đọc danh sách hiện có
      final existing = prefs.getString(_kPendingKey);
      final List<Map<String, dynamic>> pending = existing != null
          ? List<Map<String, dynamic>>.from(jsonDecode(existing))
          : [];

      // Tạo local ID để tracking
      final localId = 'offline_${DateTime.now().millisecondsSinceEpoch}';

      // Chuẩn bị data để lưu: createdAt dưới dạng ISO string (JSON-safe)
      final sosMap = Map<String, dynamic>.from(sos.toMap());
      sosMap['localId'] = localId;
      sosMap['localSavedAt'] = DateTime.now().toIso8601String();
      // Timestamp không JSON-serializable → lưu dưới dạng milliseconds
      if (sosMap['createdAt'] is Timestamp) {
        final ts = sosMap['createdAt'] as Timestamp;
        sosMap['createdAt'] = ts.millisecondsSinceEpoch;
      }

      pending.add(sosMap);
      await prefs.setString(_kPendingKey, jsonEncode(pending));

      // Cập nhật counter
      pendingCount.value = pending.length;

      debugPrint(
          '✅ OfflineSos: Đã lưu SOS cục bộ (ID: $localId) — ${pending.length} pending');
      return localId;
    } catch (e) {
      debugPrint('❌ OfflineSos.saveOfflineSos error: $e');
      return 'offline_error';
    }
  }

  // ─────────────────────────────────────────────
  // ĐỌC DANH SÁCH SOS ĐANG CHỜ ĐỒNG BỘ
  // ─────────────────────────────────────────────
  Future<List<Map<String, dynamic>>> getPendingSos() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final json = prefs.getString(_kPendingKey);
      if (json == null || json.isEmpty) return [];
      return List<Map<String, dynamic>>.from(jsonDecode(json));
    } catch (_) {
      return [];
    }
  }

  Future<void> _refreshPendingCount() async {
    final list = await getPendingSos();
    pendingCount.value = list.length;
  }

  // ─────────────────────────────────────────────
  // ĐỒNG BỘ CÁC SOS OFFLINE LÊN FIRESTORE
  // Gọi tự động khi có kết nối, hoặc gọi thủ công
  // ─────────────────────────────────────────────
  Future<int> syncPendingSos() async {
    if (_isSyncing) return 0;

    final pending = await getPendingSos();
    if (pending.isEmpty) return 0;

    _isSyncing = true;
    int syncedCount = 0;
    final List<Map<String, dynamic>> failed = [];

    debugPrint(
        '🔄 OfflineSos: Bắt đầu đồng bộ ${pending.length} SOS offline...');

    for (final rawData in pending) {
      try {
        // Tái tạo data để upload
        final uploadData = Map<String, dynamic>.from(rawData);

        // Xóa các field tạm
        uploadData.remove('localId');
        uploadData.remove('localSavedAt');

        // Khôi phục createdAt từ milliseconds → Timestamp
        if (uploadData['createdAt'] is int) {
          uploadData['createdAt'] = Timestamp.fromMillisecondsSinceEpoch(
              uploadData['createdAt'] as int);
        } else {
          uploadData['createdAt'] = FieldValue.serverTimestamp();
        }

        // Đánh dấu đây là SOS được sync từ offline
        uploadData['syncedFromOffline'] = true;
        uploadData['syncedAt'] = FieldValue.serverTimestamp();

        await _db.collection('sos_signals').add(uploadData);
        syncedCount++;
        debugPrint(
            '✅ OfflineSos: Đã đồng bộ SOS (localId: ${rawData['localId']})');
      } catch (e) {
        debugPrint('❌ OfflineSos: Lỗi đồng bộ SOS: $e');
        failed.add(rawData);
      }
    }

    // Cập nhật storage: chỉ giữ lại những cái thất bại
    final prefs = await SharedPreferences.getInstance();
    if (failed.isEmpty) {
      await prefs.remove(_kPendingKey);
      debugPrint(
          '✅ OfflineSos: Đồng bộ hoàn tất — $syncedCount SOS đã được gửi');
    } else {
      await prefs.setString(_kPendingKey, jsonEncode(failed));
      debugPrint(
          '⚠️ OfflineSos: Còn ${failed.length} SOS chưa đồng bộ được');
    }

    pendingCount.value = failed.length;
    _isSyncing = false;
    return syncedCount;
  }

  // ─────────────────────────────────────────────
  // XÓA TẤT CẢ SOS PENDING (debug / reset)
  // ─────────────────────────────────────────────
  Future<void> clearAllPending() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kPendingKey);
    pendingCount.value = 0;
    debugPrint('🗑️ OfflineSos: Đã xóa tất cả SOS offline đang chờ');
  }

  // ─────────────────────────────────────────────
  // GIẢI PHÓNG TÀI NGUYÊN
  // ─────────────────────────────────────────────
  void dispose() {
    _connectivitySub?.cancel();
    isOffline.dispose();
    pendingCount.dispose();
  }
}