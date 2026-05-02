import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/models.dart';

class RelativesService {
  static RelativesService? _instance;
  static RelativesService get instance =>
      _instance ??= RelativesService._();
  RelativesService._();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Get relatives stream
  Stream<List<RelativeModel>> getRelatives(String userId) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('relatives')
        .orderBy('addedAt', descending: false)
        .snapshots()
        .map((snapshot) => snapshot.docs
        .map((doc) => RelativeModel.fromMap(doc.data(), doc.id))
        .toList());
  }

  // Add relative
  Future<void> addRelative({
    required String userId,
    required String name,
    required String phoneNumber,
  }) async {
    // Check if user with this phone exists in app
    String? linkedUserId;
    final userQuery = await _firestore
        .collection('users')
        .where('phoneNumber', isEqualTo: phoneNumber)
        .limit(1)
        .get();
    if (userQuery.docs.isNotEmpty) {
      linkedUserId = userQuery.docs.first.id;
    }

    await _firestore
        .collection('users')
        .doc(userId)
        .collection('relatives')
        .add({
      'name': name,
      'phoneNumber': phoneNumber,
      'userId': linkedUserId,
      'addedAt': FieldValue.serverTimestamp(),
    });
  }

  // Delete relative
  Future<void> deleteRelative(String userId, String relativeId) async {
    await _firestore
        .collection('users')
        .doc(userId)
        .collection('relatives')
        .doc(relativeId)
        .delete();
  }

  // Update relative
  Future<void> updateRelative(
      String userId,
      String relativeId,
      String name,
      String phone,
      ) async {
    await _firestore
        .collection('users')
        .doc(userId)
        .collection('relatives')
        .doc(relativeId)
        .update({'name': name, 'phoneNumber': phone});
  }
}