// lib/controller/sos_controller.dart
// Controller điều phối luồng SOS từ UI → Service layer

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_provider.dart';
import '../models/models.dart';
import '../models/indoor_location_data.dart';
import '../models/sos_model.dart';
import '../service/emergency_service.dart';
import '../service/location_service.dart';
import '../service/offline_sos_service.dart';

class SosController {
  SosController._();
  static final SosController instance = SosController._();

  bool _isSending = false;
  String? _activeEmergencyId;

  bool get isSending => _isSending;
  String? get activeEmergencyId => _activeEmergencyId;

  Future<String?> sendSos({
    required BuildContext context,
    required String message,
    required EmergencyTarget target,
    List<String>? targetRelativeIds,
    bool notifyPolice = false,
    bool notifyFire = false,
    bool notifyMedical = false,
    IndoorLocationData? indoorData,
  }) async {
    if (_isSending) return null;
    _isSending = true;

    try {
      final provider = context.read<AppProvider>();
      final user = provider.currentUser;
      if (user == null) return null;

      final position = await LocationService.instance.getCurrentPosition();
      final lat = position?.latitude ?? user.latitude ?? 10.7769;
      final lng = position?.longitude ?? user.longitude ?? 106.7009;

      final isOnline = await OfflineSosService.instance.hasInternetConnection();

      if (!isOnline) {
        final sos = SosModel(
          id: '',
          userId: user.uid,
          userName: user.fullName,
          userPhone: user.phoneNumber,
          userEmail: user.email,
          latitude: lat,
          longitude: lng,
          message: message,
          createdAt: DateTime.now(),
        );
        await OfflineSosService.instance.saveOfflineSos(sos);
        return 'offline';
      }

      final emergencyId = await EmergencyService.instance.sendEmergency(
        user: user,
        latitude: lat,
        longitude: lng,
        message: message,
        target: target,
        targetRelativeIds: targetRelativeIds,
        notifyAuthorities: notifyPolice || notifyFire || notifyMedical,
        notifyPolice: notifyPolice,
        notifyFire: notifyFire,
        notifyMedical: notifyMedical,
        indoorData: indoorData,
      );

      if (emergencyId != null) {
        _activeEmergencyId = emergencyId;
      }
      return emergencyId;
    } catch (e) {
      debugPrint('[SosController] sendSos error: $e');
      return null;
    } finally {
      _isSending = false;
    }
  }

  Future<void> cancelSos(BuildContext context) async {
    if (_activeEmergencyId == null) return;
    try {
      await EmergencyService.instance.cancelEmergency(_activeEmergencyId!);
      _activeEmergencyId = null;
      if (context.mounted) {
        context.read<AppProvider>().cancelSos();
      }
    } catch (e) {
      debugPrint('[SosController] cancelSos error: $e');
    }
  }

  void reset() {
    _isSending = false;
    _activeEmergencyId = null;
  }
}
