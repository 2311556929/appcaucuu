// lib/service/audio_ai_service.dart
// TÍNH NĂNG: Edge AI nhận diện giọng nói & phát hiện âm thanh bất thường
// - Voice Activation: nhận dạng từ khóa cầu cứu bằng giọng nói (offline)
// - Sound Anomaly Detection: phát hiện tiếng hét, tiếng va chạm, tiếng súng, tiếng đổ vỡ
// - Tự động kích hoạt SOS khi nạn nhân bị ngất hoặc bị khống chế
// Chạy hoàn toàn on-device (Edge AI) – không cần kết nối mạng

import 'dart:async';
import 'dart:typed_data';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:record/record.dart';
import 'package:permission_handler/permission_handler.dart';

// =====================================================================
// ENUM: Loại âm thanh bất thường được phát hiện
// =====================================================================
enum AnomalySoundType {
  scream,        // Tiếng hét/la hét
  crash,         // Va chạm tai nạn
  gunshot,       // Tiếng súng
  glassBreaking, // Tiếng kính/đồ vỡ
  sosKeyword,    // Từ khóa cầu cứu bằng giọng nói
  unknown,
}

// =====================================================================
// MODEL: Kết quả phân tích âm thanh
// =====================================================================
class AudioAnalysisResult {
  final AnomalySoundType type;
  final double confidence; // 0.0 - 1.0
  final String description;
  final bool shouldTriggerSos;

  const AudioAnalysisResult({
    required this.type,
    required this.confidence,
    required this.description,
    required this.shouldTriggerSos,
  });
}

// =====================================================================
// SERVICE: Audio AI Service
// =====================================================================
class AudioAiService extends ChangeNotifier {
  // Singleton
  static AudioAiService? _instance;
  static AudioAiService get instance => _instance ??= AudioAiService._();
  AudioAiService._();

  final AudioRecorder _recorder = AudioRecorder();

  bool _isRunning = false;
  bool _isEnabled = false;
  String _statusText = 'Chưa khởi tạo';
  AnomalySoundType? _lastDetectedType;
  double _currentAmplitude = 0.0;

  bool get isRunning => _isRunning;
  bool get isEnabled => _isEnabled;
  String get statusText => _statusText;
  AnomalySoundType? get lastDetectedType => _lastDetectedType;
  double get currentAmplitude => _currentAmplitude;

  // Callback khi phát hiện âm thanh bất thường
  void Function(AudioAnalysisResult result)? onAnomalyDetected;

  // Timer lấy mẫu amplitude liên tục
  Timer? _amplitudeTimer;

  // Lịch sử amplitude để phân tích pattern
  final List<double> _amplitudeHistory = [];
  static const int _historySize = 20; // 2 giây @ 100ms/sample
  static const double _dbSilenceThreshold = -40.0;

  // Cooldown tránh kích hoạt nhiều lần
  bool _sosCooldown = false;
  DateTime? _lastTriggerTime;

  // Danh sách từ khóa Voice Activation (khớp với VoiceSosService)
  static const List<String> _voiceKeywords = [
    'cứu tôi', 'cứu với', 'cứu tôi với', 'giúp tôi',
    'giúp đỡ', 'help me', 'help', 'sos', 'khẩn cấp', 'cứu',
    'bắt cóc', 'cướp', 'bị đánh', 'nguy hiểm',
  ];

  // ==================== KHỞI TẠO ====================
  Future<bool> initialize() async {
    try {
      final micStatus = await Permission.microphone.request();
      if (!micStatus.isGranted) {
        _statusText = 'Chưa cấp quyền microphone';
        notifyListeners();
        return false;
      }

      final hasPermission = await _recorder.hasPermission();
      if (!hasPermission) {
        _statusText = 'Không có quyền ghi âm';
        notifyListeners();
        return false;
      }

      _statusText = 'Sẵn sàng';
      notifyListeners();
      return true;
    } catch (e) {
      _statusText = 'Lỗi khởi tạo AudioAI: $e';
      notifyListeners();
      return false;
    }
  }

  // ==================== BẬT/TẮT ====================
  Future<void> setEnabled(bool enabled) async {
    _isEnabled = enabled;
    if (enabled) {
      await startMonitoring();
    } else {
      await stopMonitoring();
    }
    notifyListeners();
  }

  // ==================== BẮT ĐẦU GIÁM SÁT ====================
  Future<void> startMonitoring() async {
    if (_isRunning) return;

    try {
      // Ghi âm liên tục với sample rate thấp (tiết kiệm pin)
      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 16000, // 16kHz – đủ cho phân tích âm thanh
          numChannels: 1,    // Mono
          bitRate: 128000,
          noiseSuppress: false, // Tắt noise suppression để phát hiện được âm thanh bất thường
        ),
        path: '/dev/null', // Không lưu file, chỉ phân tích real-time
      );

      // Poll amplitude mỗi 100ms
      _amplitudeTimer = Timer.periodic(
        const Duration(milliseconds: 100),
            (_) => _sampleAmplitude(),
      );

      _isRunning = true;
      _statusText = '🎙️ Đang giám sát âm thanh...';
      notifyListeners();
    } catch (e) {
      _isRunning = false;
      _statusText = 'Lỗi bắt đầu giám sát: $e';
      notifyListeners();
    }
  }

  // ==================== DỪNG GIÁM SÁT ====================
  Future<void> stopMonitoring() async {
    _amplitudeTimer?.cancel();
    _amplitudeTimer = null;

    if (_isRunning) {
      await _recorder.stop();
      _isRunning = false;
    }

    _amplitudeHistory.clear();
    _statusText = _isEnabled ? 'Đã tạm dừng' : 'Đã tắt';
    notifyListeners();
  }

  // ==================== LẤY MẪU AMPLITUDE ====================
  Future<void> _sampleAmplitude() async {
    try {
      final amplitude = await _recorder.getAmplitude();
      final db = amplitude.current;

      _currentAmplitude = db;

      // Chuẩn hóa dB về [0.0, 1.0] (dB thường âm, -60 = yên tĩnh, 0 = max)
      final normalized = _normalizeDb(db);

      _amplitudeHistory.add(normalized);
      if (_amplitudeHistory.length > _historySize) {
        _amplitudeHistory.removeAt(0);
      }

      // Phân tích pattern khi đủ lịch sử
      if (_amplitudeHistory.length >= _historySize ~/ 2) {
        _analyzePattern();
      }

      notifyListeners();
    } catch (_) {
      // Bỏ qua lỗi đọc amplitude
    }
  }

  // Chuẩn hóa dB: -60dB → 0.0, 0dB → 1.0
  double _normalizeDb(double db) {
    const minDb = -60.0;
    const maxDb = 0.0;
    return ((db - minDb) / (maxDb - minDb)).clamp(0.0, 1.0);
  }

  // ==================== PHÂN TÍCH PATTERN (EDGE AI) ====================
  //
  // Thuật toán on-device không cần model ML phức tạp:
  // - Tiếng hét: amplitude đột ngột tăng cao (>0.85) và duy trì >0.5s
  // - Va chạm:   amplitude tăng rất nhanh (spike) rồi giảm ngay (<200ms)
  // - Tiếng súng: spike cực ngắn (<50ms) với amplitude >0.95
  // - Tiếng vỡ:  nhiều spike nhỏ nhanh kế tiếp nhau trong <500ms
  //
  void _analyzePattern() {
    if (_sosCooldown) return;

    final history = List<double>.from(_amplitudeHistory);
    final latest = history.last;
    final avg = history.reduce((a, b) => a + b) / history.length;
    final maxVal = history.reduce(math.max);
    final variance = _calculateVariance(history, avg);

    AnomalySoundType? detected;
    double confidence = 0.0;

    // --- Phát hiện TIẾNG HÉT ---
    // Amplitude cao bền vững (>0.75) trong nhiều sample liên tiếp
    if (latest > 0.75 && avg > 0.65) {
      final sustainedHighCount = history.where((v) => v > 0.70).length;
      if (sustainedHighCount >= 5) {
        detected = AnomalySoundType.scream;
        confidence = math.min(0.95, 0.6 + (sustainedHighCount / _historySize) * 0.35);
      }
    }

    // --- Phát hiện VA CHẠM / TAI NẠN ---
    // Amplitude đột ngột tăng rất cao rồi giảm ngay (spike pattern)
    if (detected == null && maxVal > 0.90) {
      final prevAvg = history.take(history.length - 3).toList();
      if (prevAvg.isNotEmpty) {
        final prevMean = prevAvg.reduce((a, b) => a + b) / prevAvg.length;
        if (maxVal - prevMean > 0.60 && variance > 0.08) {
          detected = AnomalySoundType.crash;
          confidence = math.min(0.90, 0.55 + (maxVal - prevMean) * 0.35);
        }
      }
    }

    // --- Phát hiện TIẾNG SÚNG ---
    // Spike cực ngắn, amplitude > 0.95, variance rất thấp sau spike
    if (detected == null && latest > 0.95 && variance < 0.03) {
      final recentHigh = history.takeLast(3).where((v) => v > 0.90).length;
      if (recentHigh <= 2 && avg < 0.40) {
        detected = AnomalySoundType.gunshot;
        confidence = 0.70;
      }
    }

    // --- Phát hiện TIẾNG VỠ ---
    // Nhiều spike ngắn liên tiếp (oscillation nhanh với variance cao)
    if (detected == null && variance > 0.15 && avg > 0.45 && maxVal > 0.80) {
      final spikes = _countSpikes(history, 0.65);
      if (spikes >= 3) {
        detected = AnomalySoundType.glassBreaking;
        confidence = math.min(0.85, 0.50 + (spikes / 10) * 0.35);
      }
    }

    // Kích hoạt khi confidence đủ cao
    if (detected != null && confidence >= 0.65) {
      _triggerAnomaly(detected, confidence);
    }
  }

  // Đếm số spike vượt ngưỡng trong lịch sử
  int _countSpikes(List<double> data, double threshold) {
    int count = 0;
    bool wasAbove = false;
    for (final val in data) {
      if (val > threshold && !wasAbove) {
        count++;
        wasAbove = true;
      } else if (val <= threshold) {
        wasAbove = false;
      }
    }
    return count;
  }

  // Tính variance
  double _calculateVariance(List<double> data, double mean) {
    if (data.isEmpty) return 0.0;
    final sumSq = data.map((v) => (v - mean) * (v - mean)).reduce((a, b) => a + b);
    return sumSq / data.length;
  }

  // ==================== KÍCH HOẠT ANOMALY ====================
  void _triggerAnomaly(AnomalySoundType type, double confidence) {
    // Cooldown 10 giây
    final now = DateTime.now();
    if (_lastTriggerTime != null &&
        now.difference(_lastTriggerTime!).inSeconds < 10) return;

    _sosCooldown = true;
    _lastTriggerTime = now;
    _lastDetectedType = type;

    Future.delayed(const Duration(seconds: 10), () {
      _sosCooldown = false;
    });

    final descriptions = {
      AnomalySoundType.scream: 'Phát hiện tiếng hét/la hét bất thường',
      AnomalySoundType.crash: 'Phát hiện âm thanh va chạm/tai nạn',
      AnomalySoundType.gunshot: 'Phát hiện âm thanh giống tiếng súng',
      AnomalySoundType.glassBreaking: 'Phát hiện tiếng kính/đồ vỡ',
      AnomalySoundType.sosKeyword: 'Phát hiện từ khóa cầu cứu',
      AnomalySoundType.unknown: 'Âm thanh bất thường',
    };

    final result = AudioAnalysisResult(
      type: type,
      confidence: confidence,
      description: descriptions[type] ?? 'Âm thanh bất thường',
      shouldTriggerSos: confidence >= 0.75,
    );

    if (kDebugMode) {
      debugPrint('[AudioAI] Detected: ${type.name} (conf: ${(confidence * 100).toStringAsFixed(1)}%)');
    }

    onAnomalyDetected?.call(result);
    notifyListeners();
  }

  // ==================== VOICE KEYWORD CHECK (gọi từ VoiceSosService) ====================
  /// Kiểm tra text đã nhận dạng có chứa từ khóa cầu cứu không
  static bool checkVoiceKeyword(String recognizedText) {
    final lower = recognizedText.toLowerCase().trim();
    return _voiceKeywords.any((kw) => lower.contains(kw));
  }

  // ==================== RESET ====================
  void reset() {
    _amplitudeHistory.clear();
    _lastDetectedType = null;
    _sosCooldown = false;
    _lastTriggerTime = null;
    notifyListeners();
  }

  @override
  void dispose() {
    stopMonitoring();
    _recorder.dispose();
    super.dispose();
  }
}

extension _ListExtension<T> on List<T> {
  List<T> takeLast(int n) {
    if (n >= length) return List.from(this);
    return sublist(length - n);
  }
}