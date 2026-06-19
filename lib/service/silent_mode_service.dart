// lib/service/silent_mode_service.dart
// Silent Mode Service - Chế độ im lặng tuyệt đối
// Khi kích hoạt: khóa âm thanh, rung, ẩn SosActiveScreen, hiện màn hình ngụy trang

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SilentModeService extends ChangeNotifier {
  static SilentModeService? _instance;
  static SilentModeService get instance => _instance ??= SilentModeService._();
  SilentModeService._();

  bool _isSilentModeActive = false;
  DecoyScreenType _selectedDecoy = DecoyScreenType.weather;

  bool get isSilentModeActive => _isSilentModeActive;
  DecoyScreenType get selectedDecoy => _selectedDecoy;

  static const _prefKey = 'silent_mode_active';
  static const _decoyKey = 'silent_mode_decoy';

  /// Tải trạng thái đã lưu
  Future<void> loadState() async {
    final prefs = await SharedPreferences.getInstance();
    _isSilentModeActive = prefs.getBool(_prefKey) ?? false;
    final decoyIndex = prefs.getInt(_decoyKey) ?? 0;
    _selectedDecoy = DecoyScreenType.values[decoyIndex];
    notifyListeners();
  }

  /// Kích hoạt chế độ im lặng
  Future<void> activate({DecoyScreenType? decoy}) async {
    if (decoy != null) _selectedDecoy = decoy;
    _isSilentModeActive = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefKey, true);
    await prefs.setInt(_decoyKey, _selectedDecoy.index);
    notifyListeners();
  }

  /// Tắt chế độ im lặng
  Future<void> deactivate() async {
    _isSilentModeActive = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefKey, false);
    notifyListeners();
  }

  /// Toggle nhanh
  Future<void> toggle() async {
    if (_isSilentModeActive) {
      await deactivate();
    } else {
      await activate();
    }
  }
}

/// Loại màn hình ngụy trang
enum DecoyScreenType {
  weather,   // Màn hình xem thời tiết
  news,      // Màn hình đọc báo
  calculator, // Máy tính
}

extension DecoyScreenTypeExt on DecoyScreenType {
  String get label {
    switch (this) {
      case DecoyScreenType.weather:
        return '☁️ Xem thời tiết';
      case DecoyScreenType.news:
        return '📰 Đọc báo';
      case DecoyScreenType.calculator:
        return '🔢 Máy tính';
    }
  }

  IconData get icon {
    switch (this) {
      case DecoyScreenType.weather:
        return Icons.wb_sunny_outlined;
      case DecoyScreenType.news:
        return Icons.article_outlined;
      case DecoyScreenType.calculator:
        return Icons.calculate_outlined;
    }
  }
}