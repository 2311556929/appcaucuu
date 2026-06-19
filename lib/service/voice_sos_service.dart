// lib/service/voice_sos_service.dart
// TÍNH NĂNG: Kích hoạt SOS bằng giọng nói (Voice Trigger)
// Hỗ trợ người dùng không thể thao tác tay (khuyết tật, bị khống chế, v.v.)
// Sử dụng: speech_to_text package
//
// Từ khoá kích hoạt (mặc định): "cứu tôi", "cứu với", "help me", "SOS"
// Độ nhạy: nhận dạng fuzzy match (>= 70% similarity)

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

class VoiceSosService extends ChangeNotifier {
  static VoiceSosService? _instance;
  static VoiceSosService get instance => _instance ??= VoiceSosService._();
  VoiceSosService._();

  final SpeechToText _speech = SpeechToText();

  bool _isListening = false;
  bool _isAvailable = false;
  bool _isEnabled = false;
  String _lastWords = '';
  String _statusText = 'Chưa khởi tạo';

  bool get isListening => _isListening;
  bool get isAvailable => _isAvailable;
  bool get isEnabled => _isEnabled;
  String get lastWords => _lastWords;
  String get statusText => _statusText;

  // Callback được gọi khi phát hiện từ khoá SOS
  VoidCallback? onSosTriggered;

  // Danh sách từ khoá kích hoạt (tiếng Việt + tiếng Anh)
  static const List<String> _triggerKeywords = [
    'cứu tôi',
    'cứu với',
    'cứu tôi với',
    'giúp tôi',
    'giúp đỡ',
    'help me',
    'help',
    'sos',
    'khẩn cấp',
    'cứu',
  ];

  // ==================== KHỞI TẠO ====================
  Future<bool> initialize() async {
    try {
      _isAvailable = await _speech.initialize(
        onStatus: _onSpeechStatus,
        onError: _onSpeechError,
        debugLogging: kDebugMode,
      );
      if (_isAvailable) {
        _statusText = 'Sẵn sàng';
      } else {
        _statusText = 'Thiết bị không hỗ trợ nhận dạng giọng nói';
      }
      notifyListeners();
      return _isAvailable;
    } catch (e) {
      _statusText = 'Lỗi khởi tạo: $e';
      notifyListeners();
      return false;
    }
  }

  // ==================== BẬT/TẮT TÍNH NĂNG ====================
  Future<void> setEnabled(bool enabled) async {
    _isEnabled = enabled;
    if (enabled) {
      await startListening();
    } else {
      await stopListening();
    }
    notifyListeners();
  }

  // ==================== BẮT ĐẦU LẮNG NGHE ====================
  Future<void> startListening() async {
    if (!_isAvailable || _isListening) return;

    try {
      await _speech.listen(
        onResult: _onSpeechResult,
        listenFor: const Duration(seconds: 30),  // Lắng nghe tối đa 30s
        pauseFor: const Duration(seconds: 5),    // Tạm dừng sau 5s im lặng
        partialResults: true,                     // Nhận kết quả tức thời
        localeId: 'vi_VN',                        // Ưu tiên tiếng Việt
        listenMode: ListenMode.dictation,         // Chế độ chính tả liên tục
        cancelOnError: false,                     // Không dừng khi lỗi nhỏ
      );
      _isListening = true;
      _statusText = '🎤 Đang lắng nghe...';
      notifyListeners();
    } catch (e) {
      _isListening = false;
      _statusText = 'Lỗi bắt đầu nghe: $e';
      notifyListeners();
    }
  }

  // ==================== DỪNG LẮNG NGHE ====================
  Future<void> stopListening() async {
    if (!_isListening) return;
    await _speech.stop();
    _isListening = false;
    _statusText = _isEnabled ? 'Đã tạm dừng' : 'Đã tắt';
    notifyListeners();
  }

  // ==================== XỬ LÝ KẾT QUẢ NHẬN DẠNG ====================
  void _onSpeechResult(SpeechRecognitionResult result) {
    _lastWords = result.recognizedWords.toLowerCase().trim();
    notifyListeners();

    // Kiểm tra từ khoá kích hoạt
    if (_detectSosTrigger(_lastWords)) {
      _triggerSos();
    }
  }

  // ==================== PHÁT HIỆN TỪ KHOÁ SOS ====================
  bool _detectSosTrigger(String words) {
    if (words.isEmpty) return false;

    for (final keyword in _triggerKeywords) {
      // Exact match hoặc contains
      if (words.contains(keyword)) return true;

      // Fuzzy match: tính độ tương đồng chuỗi
      if (_similarity(words, keyword) >= 0.7) return true;
    }
    return false;
  }

  // Tính hệ số tương đồng Jaccard giữa 2 chuỗi (đơn giản, hiệu quả)
  double _similarity(String a, String b) {
    if (a == b) return 1.0;
    if (a.isEmpty || b.isEmpty) return 0.0;

    final setA = a.split('').toSet();
    final setB = b.split('').toSet();
    final intersection = setA.intersection(setB).length;
    final union = setA.union(setB).length;
    return union == 0 ? 0.0 : intersection / union;
  }

  // ==================== KÍCH HOẠT SOS ====================
  void _triggerSos() {
    // Tránh kích hoạt nhiều lần liên tiếp (debounce 5 giây)
    if (_sosCooldown) return;
    _sosCooldown = true;
    Future.delayed(const Duration(seconds: 5), () => _sosCooldown = false);

    onSosTriggered?.call();

    // Tiếp tục lắng nghe sau khi kích hoạt
    if (_isEnabled) {
      Future.delayed(const Duration(seconds: 2), () {
        if (_isEnabled && !_isListening) startListening();
      });
    }
  }

  bool _sosCooldown = false;

  // ==================== CALLBACK TRẠNG THÁI ====================
  void _onSpeechStatus(String status) {
    if (status == 'done' || status == 'notListening') {
      _isListening = false;
      // Tự động tiếp tục lắng nghe nếu tính năng đang bật
      if (_isEnabled) {
        Future.delayed(const Duration(milliseconds: 500), () {
          if (_isEnabled && !_isListening) startListening();
        });
      }
      notifyListeners();
    }
  }

  void _onSpeechError(SpeechRecognitionError error) {
    // Bỏ qua lỗi "no_match" (không nhận ra từ) — không phải lỗi thực sự
    if (error.errorMsg == 'error_no_match') return;

    _isListening = false;
    _statusText = 'Lỗi nhận dạng: ${error.errorMsg}';

    // Thử khởi động lại sau lỗi nhỏ
    if (_isEnabled && error.permanent == false) {
      Future.delayed(const Duration(seconds: 2), () {
        if (_isEnabled && !_isListening) startListening();
      });
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _speech.cancel();
    super.dispose();
  }
}
