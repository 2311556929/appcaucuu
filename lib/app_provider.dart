import 'package:appcaucuu/service/auth_service.dart';
import 'package:appcaucuu/service/location_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'models/user_model.dart';
import 'models/sos_model.dart';

class AppProvider extends ChangeNotifier {
  final AuthService _authService = AuthService();

  UserModel? _currentUser;
  Position? _currentPosition;
  bool _isLoading = false;
  int _notificationCount = 0;
  String? _activeSosId;

  UserModel? get currentUser => _currentUser;
  Position? get currentPosition => _currentPosition;
  bool get isLoading => _isLoading;
  int get notificationCount => _notificationCount;
  String? get activeSosId => _activeSosId;

  void setUser(UserModel? user) {
    _currentUser = user;
    notifyListeners();
  }

  void setPosition(Position position) {
    _currentPosition = position;
    _currentUser = _currentUser?.copyWith(
      latitude: position.latitude,
      longitude: position.longitude,
    );
    notifyListeners();
  }

  void setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  void setNotificationCount(int count) {
    _notificationCount = count;
    notifyListeners();
  }

  void updateUser(UserModel user) {
    _currentUser = user;
    notifyListeners();
  }

  Future<void> loadUserData(String uid) async {
    final user = await _authService.getUserData(uid);
    if (user != null) {
      _currentUser = user;
      notifyListeners();
    }
  }

  Future<void> refreshLocation() async {
    final position = await LocationService.instance.getCurrentPosition();
    if (position != null && _currentUser != null) {
      _currentPosition = position;
      _currentUser = _currentUser!.copyWith(
        latitude: position.latitude,
        longitude: position.longitude,
      );
      await _authService.updateUserLocation(
        _currentUser!.uid,
        position.latitude,
        position.longitude,
      );
      notifyListeners();
    }
  }

  // FIX: Thêm init() - splash_screen gọi provider.init()
  Future<void> init() async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser != null) {
      await loadUserData(currentUser.uid);
      await refreshLocation();
    }
  }

  // FIX: Thêm logout() - account_screen gọi provider.logout()
  Future<void> logout() async {
    await _authService.signOut();
    _currentUser = null;
    _currentPosition = null;
    _activeSosId = null;
    _notificationCount = 0;
    notifyListeners();
  }

  // FIX: Thêm triggerSos() - sos_active_screen gọi provider.triggerSos()
  Future<String?> triggerSos({String? message}) async {
    if (_currentUser == null) return null;

    try {
      final position = await LocationService.instance.getCurrentPosition();
      final lat = position?.latitude ?? _currentUser!.latitude ?? 10.7769;
      final lng = position?.longitude ?? _currentUser!.longitude ?? 106.7009;

      final sos = SosModel(
        id: '',
        userId: _currentUser!.uid,
        userName: _currentUser!.fullName,
        userPhone: _currentUser!.phoneNumber,
        userEmail: _currentUser!.email,
        latitude: lat,
        longitude: lng,
        message: message ?? 'CẦU CỨU KHẨN CẤP!',
        targetAudience: 'all',
        isActive: true,
        createdAt: DateTime.now(),
      );

      final docRef = await FirebaseFirestore.instance
          .collection('sos_signals')
          .add(sos.toMap());

      _activeSosId = docRef.id;
      notifyListeners();
      return docRef.id;
    } catch (e) {
      debugPrint('triggerSos error: $e');
      return null;
    }
  }

  // FIX: Thêm cancelSos() - sos_active_screen gọi provider.cancelSos()
  Future<void> cancelSos() async {
    if (_activeSosId == null) return;
    try {
      await FirebaseFirestore.instance
          .collection('sos_signals')
          .doc(_activeSosId)
          .update({
        'isActive': false,
        'cancelledAt': FieldValue.serverTimestamp(),
      });
      _activeSosId = null;
      notifyListeners();
    } catch (e) {
      debugPrint('cancelSos error: $e');
    }
  }
}