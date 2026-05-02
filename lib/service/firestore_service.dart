// lib/service/firestore_service.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/sos_model.dart';
import '../models/user_model.dart';
import 'location_service.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Future<void> updateUserLocation(String uid, double lat, double lon) async {
    await _db.collection('users').doc(uid).update({
      'latitude': lat,
      'longitude': lon,
      'lastSeen': FieldValue.serverTimestamp(),
    });
  }

  Future<void> updateFcmToken(String uid, String token) async {
    await _db.collection('users').doc(uid).update({'fcmToken': token});
  }

  Future<String> createSos(SosModel sos) async {
    final doc = await _db.collection('sos_signals').add(sos.toMap());
    return doc.id;
  }

  Future<void> cancelSos(String sosId) async {
    await _db.collection('sos_signals').doc(sosId).update({
      'isActive': false,
      'cancelledAt': FieldValue.serverTimestamp(),
    });
  }

  Future<SosModel?> getActiveSos(String userId) async {
    final query = await _db
        .collection('sos_signals')
        .where('userId', isEqualTo: userId)
        .where('isActive', isEqualTo: true)
        .orderBy('createdAt', descending: true)
        .limit(1)
        .get();

    if (query.docs.isEmpty) return null;
    return SosModel.fromMap(query.docs.first.data(), query.docs.first.id);
  }

  Future<List<UserModel>> getUsersNearby(
      double lat, double lon, double radiusKm) async {
    final query = await _db
        .collection('users')
        .where('latitude', isNotEqualTo: null)
        .get();

    return query.docs
    // FIX: UserModel.fromMap nhận (Map, String uid)
        .map((doc) => UserModel.fromMap(doc.data(), doc.id))
        .where((user) {
      if (user.latitude == null || user.longitude == null) return false;
      // FIX: dùng static method thay vì instance
      final dist = LocationService.calculateDistanceStatic(
          lat, lon, user.latitude!, user.longitude!);
      return dist <= radiusKm * 1000; // km -> meters
    }).toList();
  }

  // Notifications
  Stream<List<Map<String, dynamic>>> getUserNotifications(String uid) {
    return _db
        .collection('notifications')
        .where('targetUid', isEqualTo: uid)
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots()
        .map((snap) => snap.docs.map((d) => {...d.data(), 'id': d.id}).toList());
  }

  Future<void> markNotificationRead(String notifId) async {
    await _db
        .collection('notifications')
        .doc(notifId)
        .update({'isRead': true});
  }

  Future<void> saveNotification({
    required String targetUid,
    required String title,
    required String body,
    required String type,
    String? sosId,
  }) async {
    await _db.collection('notifications').add({
      'targetUid': targetUid,
      'title': title,
      'body': body,
      'type': type,
      'sosId': sosId,
      'isRead': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<SosModel?> getSosById(String sosId) async {
    final doc = await _db.collection('sos_signals').doc(sosId).get();
    if (!doc.exists) return null;
    return SosModel.fromMap(doc.data()!, doc.id);
  }

  Future<UserModel?> getUserById(String uid) async {
    final doc = await _db.collection('users').doc(uid).get();
    if (!doc.exists) return null;
    // FIX: truyền doc.id làm uid
    return UserModel.fromMap(doc.data()!, doc.id);
  }

  Stream<List<SosModel>> getActiveSosNearby(
      double lat, double lon, double radiusKm) {
    return _db
        .collection('sos_signals')
        .where('isActive', isEqualTo: true)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) {
      return snap.docs
          .map((d) => SosModel.fromMap(d.data(), d.id))
          .where((sos) {
        // FIX: dùng static method
        final dist = LocationService.calculateDistanceStatic(
            lat, lon, sos.latitude, sos.longitude);
        return dist <= radiusKm * 1000;
      }).toList();
    });
  }
}