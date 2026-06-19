// lib/service/emergency_service.dart
// THÊM MỚI:
//   - sendEmergency / sendKidnapEmergency: lưu h3Index + indoorData
//   - _notifyNearbyUsers: dùng H3 whereIn thay vì tải full collection
//   - getNearbyEmergencies: stream theo H3 cells (không dùng lat delta nữa)
//   - updateKidnapLocation: cập nhật kèm h3Index

import 'dart:math' show sqrt, sin, cos, atan2, pi;
import 'package:appcaucuu/service/rescue_otp_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/models.dart';
import '../models/user_model.dart';
import '../models/indoor_location_data.dart';
import 'h3_service.dart';

class EmergencyService {
  static EmergencyService? _instance;
  static EmergencyService get instance => _instance ??= EmergencyService._();
  EmergencyService._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final H3Service _h3 = H3Service.instance;

  static const double _exclusionRadiusMeters = 50.0;
  static const double _minSafeDistanceMeters = 100.0;

  // ==================== GỬI CẦU CỨU THÔNG THƯỜNG ====================
  Future<String?> sendEmergency({
    required UserModel user,
    required double latitude,
    required double longitude,
    required String message,
    required EmergencyTarget target,
    List<String>? targetRelativeIds,
    bool notifyAuthorities = false,
    bool notifyPolice = true,
    bool notifyFire = true,
    bool notifyMedical = true,
    String? fcmToken,
    // ── MỚI ──
    IndoorLocationData? indoorData,
  }) async {
    try {
      // Tính H3 index trước khi tạo emergency
      final h3Idx = _h3.getH3Index(latitude, longitude,
          resolution: H3Service.resTracking);

      final emergency = EmergencyModel(
        id: '',
        userId: user.uid,
        userName: user.fullName,
        userPhone: user.phoneNumber,
        userEmail: user.email,
        latitude: latitude,
        longitude: longitude,
        message: message.isEmpty ? 'Cần giúp đỡ khẩn cấp!' : message,
        target: target,
        status: EmergencyStatus.active,
        createdAt: DateTime.now(),
        targetRelativeIds: targetRelativeIds,
        h3Index: h3Idx,        // MỚI
        indoorData: indoorData, // MỚI
      );

      final docRef = await _db.collection('emergencies').add({
        ...emergency.toMap(),
        'senderFcmToken': fcmToken ?? '',
        'rescuerConfirmed': false,
        'rescuerName': null,
        'rescuerPhone': null,
        'rescuerUid': null,
      });

      final List<Future> tasks = [
        _notifyNearbyUsers(
          emergencyId: docRef.id,
          senderUser: user,
          latitude: latitude,
          longitude: longitude,
          target: target,
          targetRelativeIds: targetRelativeIds,
          h3Index: h3Idx,       // MỚI
          indoorData: indoorData,
        ),
      ];

      if (notifyAuthorities || target == EmergencyTarget.authorities) {
        tasks.add(_notifyAuthoritiesGeneral(
          emergencyId: docRef.id,
          senderUser: user,
          latitude: latitude,
          longitude: longitude,
          message: message,
          notifyPolice: notifyPolice,
          notifyFire: notifyFire,
          notifyMedical: notifyMedical,
          indoorData: indoorData, // MỚI
        ));
      }

      await Future.wait(tasks);
      return docRef.id;
    } catch (e) {
      return null;
    }
  }

  // ==================== GỬI ĐẾN CƠ QUAN CHỨC NĂNG ====================
  Future<void> _notifyAuthoritiesGeneral({
    required String emergencyId,
    required UserModel senderUser,
    required double latitude,
    required double longitude,
    required String message,
    bool notifyPolice = true,
    bool notifyFire = true,
    bool notifyMedical = true,
    // ── MỚI ──
    IndoorLocationData? indoorData,
  }) async {
    try {
      // Tạo mô tả vị trí thông minh cho cơ quan chức năng
      final locationNote = indoorData != null
          ? '${indoorData.summaryText} '
          '(tầng: ${indoorData.estimatedFloor ?? "?"}, '
          'độ chính xác: ${indoorData.accuracyMeters?.toStringAsFixed(0) ?? "?"}m)'
          : 'Ngoài trời';

      await _db.collection('authority_alerts').doc(emergencyId).set({
        'emergencyId': emergencyId,
        'status': 'EMERGENCY',
        'victimId': senderUser.uid,
        'victimName': senderUser.fullName,
        'victimPhone': senderUser.phoneNumber,
        'victimEmail': senderUser.email,
        'lastLat': latitude,
        'lastLng': longitude,
        // ── MỚI: thông tin trong nhà ──────────────────────────────────
        'locationNote': locationNote,
        if (indoorData != null) 'indoorData': indoorData.toMap(),
        if (indoorData?.estimatedFloor != null)
          'estimatedFloor': indoorData!.estimatedFloor,
        if (indoorData?.estimatedZone != null)
          'estimatedZone': indoorData!.estimatedZone,
        // ─────────────────────────────────────────────────────────────
        'message': message.isEmpty ? 'Cần giúp đỡ khẩn cấp!' : message,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'priorityLevel': 'HIGH',
        'sosType': 'general',
        'realtimeGpsStream': false,
        'isResolved': false,
        'notifyPolice': notifyPolice,
        'notifyFire': notifyFire,
        'notifyMedical': notifyMedical,
      });
    } catch (_) {}
  }

  // ==================== GỬI CẦU CỨU CHẾ ĐỘ BẮT CÓC ====================
  Future<String?> sendKidnapEmergency({
    required UserModel user,
    required double latitude,
    required double longitude,
    required String message,
    required List<String> relativeIds,
    String? fcmToken,
    // ── MỚI ──
    IndoorLocationData? indoorData,
  }) async {
    try {
      final h3Idx = _h3.getH3Index(latitude, longitude,
          resolution: H3Service.resTracking);

      final emergencyData = {
        'userId': user.uid,
        'userName': user.fullName,
        'userPhone': user.phoneNumber,
        'userEmail': user.email,
        'latitude': latitude,
        'longitude': longitude,
        'message': message.isEmpty ? 'BẮT CÓC/TRUY ĐUỔI KHẨN CẤP!' : message,
        'target': 'kidnap',
        'status': 'CRITICAL_KIDNAP',
        'sosType': 'kidnap',
        'createdAt': FieldValue.serverTimestamp(),
        'targetRelativeIds': relativeIds,
        'exclusionZoneApplied': true,
        'exclusionRadiusMeters': _exclusionRadiusMeters,
        'realtimeTracking': true,
        'senderFcmToken': fcmToken ?? '',
        'rescuerConfirmed': false,
        'rescuerName': null,
        'rescuerPhone': null,
        'rescuerUid': null,
        // ── MỚI ──
        'h3Index': h3Idx,
        if (indoorData != null) 'indoorData': indoorData.toMap(),
      };

      final docRef = await _db.collection('emergencies').add(emergencyData);
      final emergencyId = docRef.id;

      await Future.wait([
        _notifyRelativesOnly(
          emergencyId: emergencyId,
          senderUser: user,
          latitude: latitude,
          longitude: longitude,
          relativeIds: relativeIds,
          indoorData: indoorData,
        ),
        _notifyAuthorities(
          emergencyId: emergencyId,
          senderUser: user,
          latitude: latitude,
          longitude: longitude,
          indoorData: indoorData,
        ),
      ]);

      return emergencyId;
    } catch (e) {
      return null;
    }
  }

  // ==================== XÁC NHẬN ĐẾN CỨU ====================
  Future<bool> confirmRescue({
    required String emergencyId,
    required String rescuerUid,
    required String rescuerName,
    required String rescuerPhone,
    String? victimUid,
  }) async {
    try {
      await _db.collection('emergencies').doc(emergencyId).update({
        'rescuerConfirmed': true,
        'rescuerUid': rescuerUid,
        'rescuerName': rescuerName,
        'rescuerPhone': rescuerPhone,
        'rescuerConfirmedAt': FieldValue.serverTimestamp(),
      });

      if (victimUid != null && victimUid.isNotEmpty) {
        final notifRef = _db.collection('notifications').doc();
        await notifRef.set({
          'targetUid': victimUid,
          'title': '✅ Có người đang đến cứu bạn!',
          'body': '$rescuerName đang trên đường đến. SĐT: $rescuerPhone',
          'type': 'rescuer_coming',
          'emergencyId': emergencyId,
          'sosId': emergencyId,
          'senderId': rescuerUid,
          'senderName': rescuerName,
          'senderPhone': rescuerPhone,
          'isRead': false,
          'priority': 'HIGH',
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      return true;
    } catch (e) {
      return false;
    }
  }

  // ==================== HỦY CẦU CỨU ====================
  Future<void> cancelEmergency(String id) async {
    await _db.collection('emergencies').doc(id).update({'status': 'cancelled'});
  }

  // ==================== LẤY EMERGENCY THEO ID ====================
  Future<EmergencyModel?> getEmergency(String id) async {
    final doc = await _db.collection('emergencies').doc(id).get();
    if (!doc.exists) return null;
    return EmergencyModel.fromMap(doc.data()!, doc.id);
  }

  // ==================== STREAM THÔNG BÁO USER ====================
  Stream<List<NotificationModel>> getUserNotifications(String userId) {
    return _db
        .collection('notifications')
        .where('targetUid', isEqualTo: userId)
        .limit(50)
        .snapshots()
        .map((snap) {
          // FIX: Sort client-side để tránh lỗi Firestore composite index
          final list = snap.docs
              .map((d) => NotificationModel.fromMap(d.data(), d.id))
              .toList();
          list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
          return list;
        });
  }

  // ==================== STREAM EMERGENCY REAL-TIME ====================
  Stream<Map<String, dynamic>?> streamEmergency(String emergencyId) {
    return _db
        .collection('emergencies')
        .doc(emergencyId)
        .snapshots()
        .map((snap) => snap.data());
  }

  // ==================== ĐÁNH DẤU ĐÃ ĐỌC ====================
  Future<void> markNotificationRead(String notifId) async {
    await _db
        .collection('notifications')
        .doc(notifId)
        .update({'isRead': true});
  }

  // ==================== STREAM EMERGENCY GẦN ĐÓ (dùng H3) ====================
  /// MỚI: Thay lọc lat delta bằng H3 whereIn → không méo ở kinh độ xa tâm
  Stream<List<EmergencyModel>> getNearbyEmergencies(
      double lat, double lng, double radiusKm) {
    final centerCell =
    _h3.getH3Index(lat, lng, resolution: H3Service.resFirestoreQuery);
    final nearbyCells = _h3.getNearbyCells(centerCell, k: 1);

    return _db
        .collection('emergencies')
        .where('status', isEqualTo: 'active')
        .where('h3Index', whereIn: nearbyCells)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs
        .map((d) => EmergencyModel.fromMap(d.data(), d.id))
        .where((e) {
      final dist = _distanceMeters(lat, lng, e.latitude, e.longitude);
      return dist <= radiusKm * 1000;
    })
        .toList());
  }

  // ==================== THÔNG BÁO NGƯỜI GẦN (dùng H3) ====================
  /// MỚI: Dùng H3 whereIn thay vì tải toàn bộ users collection
  Future<void> _notifyNearbyUsers({
    required String emergencyId,
    required UserModel senderUser,
    required double latitude,
    required double longitude,
    required EmergencyTarget target,
    List<String>? targetRelativeIds,
    // ── MỚI ──
    String? h3Index,
    IndoorLocationData? indoorData,
  }) async {
    try {
      // Lấy H3 cells lân cận (7 cells, fit trong whereIn ≤ 10)
      final centerCell = h3Index ??
          _h3.getH3Index(latitude, longitude,
              resolution: H3Service.resFirestoreQuery);
      final nearbyCells = _h3.getNearbyCells(centerCell, k: 1);

      // Query chỉ users trong vùng H3 (thay vì tải all)
      final usersSnap = await _db
          .collection('users')
          .where('h3Index', whereIn: nearbyCells)
          .get();

      // Fallback: nếu không có user nào có h3Index (dữ liệu cũ) → tải all
      final docsToProcess = usersSnap.docs.isNotEmpty
          ? usersSnap.docs
          : (await _db.collection('users').get()).docs;

      const radiusKm = 5.0;
      final batch = _db.batch();
      int count = 0;

      // Tạo mô tả vị trí thông minh
      final locationDesc = indoorData != null &&
          indoorData.environment != IndoorEnvironment.outdoor
          ? ' (${indoorData.summaryText})'
          : '';

      for (final doc in docsToProcess) {
        if (doc.id == senderUser.uid) continue;

        final data = doc.data();
        final userLat = (data['latitude'] as num?)?.toDouble();
        final userLng = (data['longitude'] as num?)?.toDouble();
        if (userLat == null || userLng == null) continue;

        // Kiểm tra khoảng cách chính xác
        final dist =
        _distanceMeters(latitude, longitude, userLat, userLng);
        if (dist > radiusKm * 1000) continue;

        if (target == EmergencyTarget.relatives) {
          if (targetRelativeIds == null ||
              !targetRelativeIds.contains(doc.id)) continue;
        }

        final notifRef = _db.collection('notifications').doc();
        batch.set(notifRef, {
          'targetUid': doc.id,
          'title': '🚨 CẦU CỨU KHẨN CẤP!',
          'body':
          '${senderUser.fullName} cần giúp đỡ khẩn cấp ở gần bạn!$locationDesc',
          'type': 'sos',
          'sosId': emergencyId,
          'emergencyId': emergencyId,
          'senderId': senderUser.uid,
          'senderName': senderUser.fullName,
          'senderPhone': senderUser.phoneNumber,
          'senderEmail': senderUser.email,
          'senderLat': latitude,
          'senderLng': longitude,
          // ── MỚI: đính kèm floor info nếu trong nhà ──
          if (indoorData?.estimatedFloor != null)
            'senderFloor': indoorData!.estimatedFloor,
          if (indoorData?.estimatedZone != null)
            'senderZone': indoorData!.estimatedZone,
          'isRead': false,
          'createdAt': FieldValue.serverTimestamp(),
        });

        count++;
        if (count >= 400) {
          await batch.commit();
          count = 0;
        }
      }

      if (count > 0) await batch.commit();
    } catch (_) {}
  }

  // ==================== TÍNH KHOẢNG CÁCH HAVERSINE ====================
  double _distanceMeters(
      double lat1, double lng1, double lat2, double lng2) {
    const r = 6371000.0;
    final dLat = (lat2 - lat1) * pi / 180;
    final dLng = (lng2 - lng1) * pi / 180;
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(lat1 * pi / 180) *
            cos(lat2 * pi / 180) *
            sin(dLng / 2) *
            sin(dLng / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return r * c;
  }

  // ==================== THÔNG BÁO NGƯỜI THÂN (CHẾ ĐỘ BẮT CÓC) ====================
  Future<void> _notifyRelativesOnly({
    required String emergencyId,
    required UserModel senderUser,
    required double latitude,
    required double longitude,
    required List<String> relativeIds,
    IndoorLocationData? indoorData,
  }) async {
    try {
      if (relativeIds.isEmpty) return;

      final locationDesc = indoorData != null &&
          indoorData.environment != IndoorEnvironment.outdoor
          ? ' Vị trí: ${indoorData.summaryText}.'
          : '';

      final batch = _db.batch();
      int count = 0;

      for (final relativeId in relativeIds) {
        final notifRef = _db.collection('notifications').doc();
        batch.set(notifRef, {
          'targetUid': relativeId,
          'title': '🆘 NGƯỜI THÂN CẦN CỨU GIÚP KHẨN CẤP!',
          'body':
          '${senderUser.fullName} đang gặp nguy hiểm! Vị trí GPS đang được theo dõi. Liên hệ ngay và báo công an!$locationDesc',
          'type': 'kidnap_sos',
          'sosId': emergencyId,
          'emergencyId': emergencyId,
          'senderId': senderUser.uid,
          'senderName': senderUser.fullName,
          'senderPhone': senderUser.phoneNumber,
          'senderEmail': senderUser.email,
          'senderLat': latitude,
          'senderLng': longitude,
          if (indoorData?.estimatedFloor != null)
            'senderFloor': indoorData!.estimatedFloor,
          'isRead': false,
          'priority': 'HIGH',
          'createdAt': FieldValue.serverTimestamp(),
        });

        count++;
        if (count >= 400) {
          await batch.commit();
          count = 0;
        }
      }

      if (count > 0) await batch.commit();
    } catch (_) {}
  }

  // ==================== THÔNG BÁO CƠ QUAN (CHẾ ĐỘ BẮT CÓC) ====================
  Future<void> _notifyAuthorities({
    required String emergencyId,
    required UserModel senderUser,
    required double latitude,
    required double longitude,
    IndoorLocationData? indoorData,
  }) async {
    try {
      final locationNote = indoorData != null
          ? indoorData.summaryText
          : 'Ngoài trời';

      await _db.collection('authority_alerts').doc(emergencyId).set({
        'emergencyId': emergencyId,
        'status': 'CRITICAL_KIDNAP',
        'victimId': senderUser.uid,
        'victimName': senderUser.fullName,
        'victimPhone': senderUser.phoneNumber,
        'victimEmail': senderUser.email,
        'lastLat': latitude,
        'lastLng': longitude,
        'locationNote': locationNote,
        if (indoorData != null) 'indoorData': indoorData.toMap(),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'priorityLevel': 'CRITICAL',
        'sosType': 'kidnap',
        'realtimeGpsStream': true,
        'isResolved': false,
      });
    } catch (_) {}
  }

  // ==================== CẬP NHẬT GPS REAL-TIME (kèm H3) ====================
  Future<void> updateKidnapLocation({
    required String emergencyId,
    required double latitude,
    required double longitude,
    // ── MỚI ──
    IndoorLocationData? indoorData,
  }) async {
    try {
      final h3Idx = _h3.getH3Index(latitude, longitude,
          resolution: H3Service.resTracking);

      await _db.collection('authority_alerts').doc(emergencyId).update({
        'lastLat': latitude,
        'lastLng': longitude,
        if (indoorData != null) ...<String, dynamic>{
          'indoorData': indoorData.toMap(),
          'locationNote': indoorData.summaryText,
          if (indoorData.estimatedFloor != null)
            'estimatedFloor': indoorData.estimatedFloor,
        },
        'updatedAt': FieldValue.serverTimestamp(),
      });
      await _db.collection('emergencies').doc(emergencyId).update({
        'latitude': latitude,
        'longitude': longitude,
        'h3Index': h3Idx, // MỚI: cập nhật H3 index theo vị trí mới
        if (indoorData != null) 'indoorData': indoorData.toMap(),
      });
    } catch (_) {}
  }

  // ==================== NHẬN CA CỨU HỘ ====================
  Future<dynamic> acceptRescue({
    required String emergencyId,
    required String victimId,
    required String rescuerId,
    String? victimFcmToken,
    String? rescuerFcmToken,
  }) async {
    try {
      final session = await RescueOtpService.instance.initiateRescue(
        emergencyId: emergencyId,
        victimId: victimId,
        rescuerId: rescuerId,
        victimFcmToken: victimFcmToken ?? '',
        rescuerFcmToken: rescuerFcmToken ?? '',
      );
      return session;
    } catch (e) {
      return null;
    }
  }
}