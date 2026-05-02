// Trong file notification_service.dart
import 'package:firebase_messaging/firebase_messaging.dart';
import 'auth_service.dart'; // import AuthService của bạn

class NotificationService {
  final FirebaseMessaging _fcm = FirebaseMessaging.instance;
  final AuthService _authService = AuthService();

  Future<void> initialize() async {
    NotificationSettings settings = await _fcm.requestPermission();

    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      String? token = await _fcm.getToken();
      final currentUser = _authService.currentUser;

      // Cập nhật token lên Firestore
      if (token != null && currentUser != null) {
        await _authService.updateFcmToken(currentUser.uid, token);
      }

      // Lắng nghe khi token thay đổi (ví dụ: đổi thiết bị, cài lại app)
      _fcm.onTokenRefresh.listen((newToken) {
        if (_authService.currentUser != null) {
          _authService.updateFcmToken(_authService.currentUser!.uid, newToken);
        }
      });
    }
  }
}