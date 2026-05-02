import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/models.dart';
import '../models/user_model.dart';

class EmergencyService {
  static EmergencyService? _instance;
  static EmergencyService get instance =>
      _instance ??= EmergencyService._();
  EmergencyService._();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Send emergency alert
  Future<String?> sendEmergency({
    required UserModel user,
    required double latitude,
    required double longitude,
    required String message,
    required EmergencyTarget target,
    List<String>? targetRelativeIds,
  }) async {
    try {
      final emergency = EmergencyModel(
        id: '',
        userId: user.uid,
        userName: user.fullName,
        userPhone: user.phoneNumber,
        userEmail: user.email,
        latitude: latitude,
        longitude: longitude,
        message: message.isEmpty
            ? 'Cần giúp đỡ khẩn cấp!'
            : message,
        target: target,
        status: EmergencyStatus.active,
        createdAt: DateTime.now(),
        targetRelativeIds: targetRelativeIds,
      );

      // Save to Firestore
      final docRef = await _firestore
          .collection('emergencies')
          .add(emergency.toMap());

      // Find nearby users and notify them
      await _notifyNearbyUsers(
        emergencyId: docRef.id,
        senderUser: user,
        latitude: latitude,
        longitude: longitude,
        target: target,
        targetRelativeIds: targetRelativeIds,
      );

      return docRef.id;
    } catch (e) {
      return null;
    }
  }

  // Cancel emergency
  Future<void> cancelEmergency(String emergencyId) async {
    await _firestore
        .collection('emergencies')
        .doc(emergencyId)
        .update({'status': 'cancelled'});
  }

  // Resolve emergency
  Future<void> resolveEmergency(String emergencyId) async {
    await _firestore
        .collection('emergencies')
        .doc(emergencyId)
        .update({'status': 'resolved'});
  }

  // Get active emergencies near user
  Stream<List<EmergencyModel>> getNearbyEmergencies(
      double lat, double lng, double radiusKm,
      ) {
    // Approximate 1 degree lat/lng ~ 111km
    double delta = radiusKm / 111.0;

    return _firestore
        .collection('emergencies')
        .where('status', isEqualTo: 'active')
        .where('latitude', isGreaterThan: lat - delta)
        .where('latitude', isLessThan: lat + delta)
        .orderBy('latitude')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => EmergencyModel.fromMap(doc.data(), doc.id))
          .toList();
    });
  }

  // Get emergency by ID
  Future<EmergencyModel?> getEmergency(String id) async {
    final doc = await _firestore.collection('emergencies').doc(id).get();
    if (!doc.exists) return null;
    return EmergencyModel.fromMap(doc.data()!, doc.id);
  }

  // Notify nearby users (writes notifications to their Firestore docs)
  Future<void> _notifyNearbyUsers({
    required String emergencyId,
    required UserModel senderUser,
    required double latitude,
    required double longitude,
    required EmergencyTarget target,
    List<String>? targetRelativeIds,
  }) async {
    try {
      // Get all users
      final usersSnapshot = await _firestore.collection('users').get();
      double radiusKm = 5.0;
      double delta = radiusKm / 111.0;

      for (final doc in usersSnapshot.docs) {
        if (doc.id == senderUser.uid) continue;

        final userData = doc.data();
        final userLat = (userData['latitude'] as num?)?.toDouble();
        final userLng = (userData['longitude'] as num?)?.toDouble();

        if (userLat == null || userLng == null) continue;

        // Check if within radius
        if ((userLat - latitude).abs() > delta ||
            (userLng - longitude).abs() > delta) continue;

        // Check target
        if (target == EmergencyTarget.relatives) {
          if (targetRelativeIds == null ||
              !targetRelativeIds.contains(doc.id)) continue;
        }

        // Write notification to user's subcollection
        await _firestore
            .collection('users')
            .doc(doc.id)
            .collection('notifications')
            .add({
          'title': '🚨 CẦU CỨU KHẨN CẤP!',
          'body':
          'Có người gặp nạn cần giúp đỡ khẩn cấp ở gần bạn!',
          'type': 'emergency',
          'emergencyId': emergencyId,
          'senderId': senderUser.uid,
          'senderName': senderUser.fullName,
          'isRead': false,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
    } catch (e) {
      // silently fail notification
    }
  }

  // Get user notifications stream
  Stream<List<NotificationModel>> getUserNotifications(String userId) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('notifications')
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots()
        .map((snapshot) => snapshot.docs
        .map((doc) => NotificationModel.fromMap(doc.data(), doc.id))
        .toList());
  }

  // Mark notification as read
  Future<void> markNotificationRead(String userId, String notifId) async {
    await _firestore
        .collection('users')
        .doc(userId)
        .collection('notifications')
        .doc(notifId)
        .update({'isRead': true});
  }
}