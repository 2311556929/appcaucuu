// lib/service/diary_service.dart
// Service quản lý nhật ký cá nhân của người dùng
// Lưu tại: users/{userId}/diary_entries/{entryId}

import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/models.dart';

class DiaryService {
  static DiaryService? _instance;
  static DiaryService get instance => _instance ??= DiaryService._();
  DiaryService._();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _entriesRef(String userId) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('diary_entries');
  }

  /// Stream danh sách nhật ký, mới nhất lên đầu
  Stream<List<DiaryEntryModel>> getEntries(String userId) {
    return _entriesRef(userId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
        .map((doc) => DiaryEntryModel.fromMap(doc.data(), doc.id))
        .toList());
  }

  /// Thêm nhật ký mới
  Future<String> addEntry({
    required String userId,
    required String title,
    required String content,
    required String mood,
  }) async {
    final entry = DiaryEntryModel(
      id: '',
      title: title,
      content: content,
      mood: mood,
      createdAt: DateTime.now(),
    );
    final docRef = await _entriesRef(userId).add(entry.toMap());
    return docRef.id;
  }

  /// Cập nhật nhật ký đã có
  Future<void> updateEntry({
    required String userId,
    required String entryId,
    required String title,
    required String content,
    required String mood,
  }) async {
    final entry = DiaryEntryModel(
      id: entryId,
      title: title,
      content: content,
      mood: mood,
      createdAt: DateTime.now(),
    );
    await _entriesRef(userId).doc(entryId).update(entry.toUpdateMap());
  }

  /// Xóa nhật ký
  Future<void> deleteEntry(String userId, String entryId) async {
    await _entriesRef(userId).doc(entryId).delete();
  }

  /// Lấy một nhật ký theo id (dùng khi cần xem chi tiết)
  Future<DiaryEntryModel?> getEntry(String userId, String entryId) async {
    final doc = await _entriesRef(userId).doc(entryId).get();
    if (!doc.exists) return null;
    return DiaryEntryModel.fromMap(doc.data()!, doc.id);
  }
}