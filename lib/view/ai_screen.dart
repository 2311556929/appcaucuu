// lib/view/ai_screen.dart
// UPGRADED: Voice AI với nhận diện giọng nói tiếng Việt nâng cao
// - Nhấn giữ nút mic để nói (push-to-talk)
// - Nhấn nhanh để bật/tắt liên tục (toggle mode)
// - Waveform animation khi đang nghe
// - Auto-detect lệnh khẩn cấp bằng giọng nói
// - TTS - AI đọc lại phản hồi
import 'dart:math';
import 'package:appcaucuu/models/sos_model.dart';
import 'package:appcaucuu/service/ai_service.dart';
import 'package:appcaucuu/theme/constant.dart';
import 'package:appcaucuu/view/sos_active_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:url_launcher/url_launcher.dart';

class AiScreen extends StatefulWidget {
  const AiScreen({super.key});
  @override
  State<AiScreen> createState() => _AiScreenState();
}

class _AiScreenState extends State<AiScreen> with TickerProviderStateMixin {
  // ==================== CONTROLLERS ====================
  final _scrollCtrl = ScrollController();
  final _textCtrl   = TextEditingController();
  final _speech     = SpeechToText();
  final _tts        = FlutterTts();

  // ==================== STATE ====================
  final List<ChatMessage> _messages = [];
  final List<Map<String, String>> _history = [];
  bool _loading       = false;
  bool _isListening   = false;
  bool _speechReady   = false;
  bool _ttsEnabled    = true;
  bool _continuousMode = false; // toggle liên tục
  String _liveText    = ''; // text đang nhận dạng realtime

  // ==================== ANIMATIONS ====================
  late AnimationController _micPulseCtrl;
  late AnimationController _waveCtrl;
  late Animation<double> _micPulse;

  // Waveform bars
  final List<double> _waveHeights = List.generate(20, (_) => 0.1);
  final _rand = Random();

  @override
  void initState() {
    super.initState();

    // Mic pulse animation
    _micPulseCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 600));
    _micPulse = Tween<double>(begin: 1.0, end: 1.25).animate(
        CurvedAnimation(parent: _micPulseCtrl, curve: Curves.easeInOut));

    // Wave animation
    _waveCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 80));
    _waveCtrl.addListener(_updateWave);

    _initSpeech();
    _initTts();
    _addWelcome();
  }

  // ==================== INIT SPEECH ====================
  Future<void> _initSpeech() async {
    _speechReady = await _speech.initialize(
      onStatus: (status) {
        if (status == 'done' || status == 'notListening') {
          if (_continuousMode && _isListening) {
            // Tự restart nếu ở continuous mode
            Future.delayed(const Duration(milliseconds: 300), () {
              if (_continuousMode && mounted) _startListening();
            });
          } else {
            setState(() => _isListening = false);
            _stopWaveAnimation();
          }
        }
      },
      onError: (error) {
        setState(() { _isListening = false; _liveText = ''; });
        _stopWaveAnimation();
        if (_continuousMode) _stopContinuous();
      },
      debugLogging: false,
    );
    setState(() {});
  }

  // ==================== INIT TTS ====================
  Future<void> _initTts() async {
    await _tts.setLanguage('vi-VN');
    await _tts.setSpeechRate(0.9);
    await _tts.setVolume(1.0);
    await _tts.setPitch(1.0);
    _tts.setCompletionHandler(() {
      // TTS xong, resume listening nếu continuous mode
    });
  }

  void _addWelcome() {
    _messages.add(ChatMessage(
      text: '👋 Xin chào! Tôi là AI Trợ Lý Khẩn Cấp.\n\n'
          'Tôi có thể giúp bạn:\n'
          '🚨 Kích hoạt cầu cứu → Nói "SOS" hoặc "cầu cứu"\n'
          '🚔 Gọi Công an 113 → Nói "gọi công an"\n'
          '🚒 Gọi Cứu hỏa 114 → Nói "gọi cứu hỏa"\n'
          '🚑 Gọi Cấp cứu 115 → Nói "gọi cấp cứu"\n'
          '🔥 Xử lý khẩn cấp → Hỏi tình huống\n\n'
          '🎤 Nhấn giữ mic để nói • Nhấn nhanh để nói liên tục',
      isUser: false,
      timestamp: DateTime.now(),
    ));
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    _textCtrl.dispose();
    _speech.stop();
    _tts.stop();
    _micPulseCtrl.dispose();
    _waveCtrl.dispose();
    super.dispose();
  }

  // ==================== WAVE ANIMATION ====================
  void _startWaveAnimation() {
    _waveCtrl.repeat();
  }

  void _stopWaveAnimation() {
    _waveCtrl.stop();
    if (mounted) {
      setState(() {
        for (int i = 0; i < _waveHeights.length; i++) {
          _waveHeights[i] = 0.1;
        }
      });
    }
  }

  void _updateWave() {
    if (!_isListening || !mounted) return;
    setState(() {
      for (int i = 0; i < _waveHeights.length; i++) {
        _waveHeights[i] = 0.15 + _rand.nextDouble() * 0.85;
      }
    });
  }

  // ==================== SPEECH RECOGNITION ====================
  Future<void> _startListening() async {
    if (!_speechReady) {
      _showNoSpeechSupport();
      return;
    }
    if (_isListening) return;

    // Check mic permission
    final hasPermission = await _speech.hasPermission;
    if (!hasPermission) {
      _showPermissionDenied();
      return;
    }

    setState(() {
      _isListening = true;
      _liveText = '';
    });

    _micPulseCtrl.repeat(reverse: true);
    _startWaveAnimation();
    HapticFeedback.mediumImpact();

    await _speech.listen(
      onResult: (SpeechRecognitionResult result) {
        setState(() => _liveText = result.recognizedWords);

        if (result.finalResult && result.recognizedWords.isNotEmpty) {
          final text = result.recognizedWords;
          setState(() { _liveText = ''; });

          if (!_continuousMode) {
            setState(() => _isListening = false);
            _micPulseCtrl.stop();
            _stopWaveAnimation();
          }

          _sendMessage(voiceText: text);
        }
      },
      localeId: 'vi-VN',
      listenMode: ListenMode.dictation,
      pauseFor: const Duration(seconds: 2),
      listenFor: const Duration(seconds: 30),
      cancelOnError: false,
      partialResults: true,
    );
  }

  Future<void> _stopListening() async {
    if (!_isListening) return;
    await _speech.stop();
    setState(() { _isListening = false; _liveText = ''; });
    _micPulseCtrl.stop();
    _stopWaveAnimation();
  }

  // Toggle continuous mode
  void _toggleContinuous() {
    HapticFeedback.heavyImpact();
    if (_continuousMode) {
      _stopContinuous();
    } else {
      setState(() => _continuousMode = true);
      _startListening();
      showTopBanner('🎤 Chế độ nghe liên tục — Nhấn mic để dừng', Colors.green);
    }
  }

  void _stopContinuous() {
    setState(() { _continuousMode = false; _isListening = false; _liveText = ''; });
    _speech.stop();
    _micPulseCtrl.stop();
    _stopWaveAnimation();
    showTopBanner('Đã dừng nghe liên tục', Colors.grey.shade700);
  }

  // ==================== TTS ====================
  Future<void> _speak(String text) async {
    if (!_ttsEnabled) return;
    // Clean text for TTS - xóa emoji, action tags
    final clean = text
        .replaceAll(RegExp(r'[^\x00-\x7F\u00C0-\u024F\u1E00-\u1EFF\s\n.,!?:0-9]'), '')
        .replaceAll(RegExp(r'\[ACTION:[^\]]+\]'), '')
        .trim();
    if (clean.isEmpty) return;
    await _tts.stop();
    await _tts.speak(clean.length > 300 ? '${clean.substring(0,300)}...' : clean);
  }

  // ==================== SEND MESSAGE ====================
  Future<void> _sendMessage({String? voiceText}) async {
    final text = (voiceText ?? _textCtrl.text).trim();
    if (text.isEmpty || _loading) return;
    _textCtrl.clear();

    setState(() {
      _messages.add(ChatMessage(
        text: text,
        isUser: true,
        timestamp: DateTime.now(),
        isVoice: voiceText != null,
      ));
      _loading = true;
    });
    _scrollToBottom();

    final response = await AiService.sendMessage(text, _history);
    _history.add({'role': 'user', 'content': text});

    if (response.hasAction) {
      _handleAction(response.action!, response.text);
    } else {
      _history.add({'role': 'assistant', 'content': response.text});
      setState(() {
        _messages.add(ChatMessage(
          text: response.text,
          isUser: false,
          timestamp: DateTime.now(),
        ));
        _loading = false;
      });
      _speak(response.text);
    }
    _scrollToBottom();
  }

  void _handleAction(String action, String responseText) {
    final displayText = responseText.isNotEmpty ? responseText : _actionText(action);

    setState(() {
      _messages.add(ChatMessage(
        text: displayText,
        isUser: false,
        timestamp: DateTime.now(),
        isAction: true,
        actionType: action,
      ));
      _loading = false;
    });
    _scrollToBottom();

    // Đọc to lệnh action
    _speak(displayText);
    HapticFeedback.heavyImpact();

    switch (action) {
      case 'SOS':
        Future.delayed(const Duration(seconds: 1), () {
          if (mounted) {
            Navigator.push(context,
                MaterialPageRoute(builder: (_) => const SosActiveScreen()));
          }
        });
        break;
      case 'CALL_POLICE':
        Future.delayed(const Duration(milliseconds: 1200), () => launchUrl(Uri.parse('tel:113')));
        break;
      case 'CALL_FIRE':
        Future.delayed(const Duration(milliseconds: 1200), () => launchUrl(Uri.parse('tel:114')));
        break;
      case 'CALL_AMBULANCE':
        Future.delayed(const Duration(milliseconds: 1200), () => launchUrl(Uri.parse('tel:115')));
        break;
    }
  }

  String _actionText(String action) {
    switch (action) {
      case 'SOS': return '🚨 Đang kích hoạt cầu cứu khẩn cấp!';
      case 'CALL_POLICE': return '🚔 Đang gọi Công an 113...';
      case 'CALL_FIRE': return '🚒 Đang gọi Cứu hỏa 114...';
      case 'CALL_AMBULANCE': return '🚑 Đang gọi Cấp cứu 115...';
      default: return '';
    }
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 150), () {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  // ==================== UI HELPERS ====================
  void showTopBanner(String msg, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg, style: const TextStyle(fontWeight: FontWeight.w600)),
      backgroundColor: color,
      duration: const Duration(seconds: 2),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
  }

  void _showNoSpeechSupport() {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('Thiết bị không hỗ trợ nhận diện giọng nói'),
      backgroundColor: AppColors.warning,
    ));
  }

  void _showPermissionDenied() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(children: [
          Icon(Icons.mic_off, color: AppColors.primary),
          SizedBox(width: 8),
          Text('Cần quyền Microphone'),
        ]),
        content: const Text(
          'Ứng dụng cần quyền truy cập microphone để nhận diện giọng nói.\n\n'
              'Vào Cài đặt → Ứng dụng → AppCauCuu → Quyền → Bật Microphone',
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
            child: const Text('Đã hiểu'),
          ),
        ],
      ),
    );
  }

  // ==================== BUILD ====================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: _buildAppBar(),
      body: Column(
        children: [
          _buildQuickActions(),
          Expanded(child: _buildMessageList()),
          if (_isListening) _buildListeningBanner(),
          _buildInputBar(),
        ],
      ),
    );
  }

  AppBar _buildAppBar() {
    return AppBar(
      title: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 28, height: 28,
          decoration: const BoxDecoration(
              color: Colors.white24, shape: BoxShape.circle),
          child: const Icon(Icons.smart_toy, size: 16, color: Colors.white),
        ),
        const SizedBox(width: 8),
        const Text('AI Trợ Lý'),
        const SizedBox(width: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
              color: Colors.white24, borderRadius: BorderRadius.circular(8)),
          child: const Text('Gemini', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
        ),
      ]),
      automaticallyImplyLeading: false,
      actions: [
        // TTS toggle
        IconButton(
          icon: Icon(
            _ttsEnabled ? Icons.volume_up : Icons.volume_off,
            color: Colors.white,
          ),
          tooltip: _ttsEnabled ? 'Tắt đọc to' : 'Bật đọc to',
          onPressed: () {
            setState(() => _ttsEnabled = !_ttsEnabled);
            if (!_ttsEnabled) _tts.stop();
            showTopBanner(
              _ttsEnabled ? '🔊 Đã bật đọc phản hồi' : '🔇 Đã tắt đọc phản hồi',
              AppColors.accent,
            );
          },
        ),
        // Clear chat
        IconButton(
          icon: const Icon(Icons.refresh_outlined, color: Colors.white),
          tooltip: 'Cuộc trò chuyện mới',
          onPressed: () {
            setState(() {
              _messages.clear();
              _history.clear();
              _addWelcome();
            });
            _tts.stop();
          },
        ),
      ],
    );
  }

  Widget _buildQuickActions() {
    final actions = [
      ('🔥 Khi cháy', 'Khi xảy ra hỏa hoạn tôi phải làm gì?'),
      ('🚗 Tai nạn', 'Xử lý tai nạn giao thông như thế nào?'),
      ('💊 Sơ cứu', 'Hướng dẫn sơ cứu cơ bản đầy đủ'),
      ('⚡ Điện giật', 'Xử lý khi người bị điện giật'),
      ('🌊 Lũ lụt', 'Khi bị lũ lụt tôi cần làm gì?'),
      ('🚨 SOS', 'Tôi cần cầu cứu khẩn cấp ngay bây giờ'),
    ];

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: actions.map((a) => GestureDetector(
            onTap: () => _sendMessage(voiceText: a.$2),
            child: Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.primary.withOpacity(0.3)),
              ),
              child: Text(a.$1,
                  style: const TextStyle(
                      color: AppColors.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w500)),
            ),
          )).toList(),
        ),
      ),
    );
  }

  Widget _buildMessageList() {
    return ListView.builder(
      controller: _scrollCtrl,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      itemCount: _messages.length + (_loading ? 1 : 0),
      itemBuilder: (_, i) {
        if (i == _messages.length) return const _TypingIndicator();
        return _MessageBubble(
          message: _messages[i],
          onSpeak: (text) => _speak(text),
        );
      },
    );
  }

  Widget _buildListeningBanner() {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      color: _continuousMode
          ? Colors.green.shade700
          : AppColors.primaryLight,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(children: [
        // Waveform
        SizedBox(
          width: 80, height: 24,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: List.generate(_waveHeights.length, (i) => AnimatedContainer(
              duration: const Duration(milliseconds: 80),
              width: 2.5,
              height: 4 + (_waveHeights[i] * 20),
              decoration: BoxDecoration(
                color: _continuousMode ? Colors.white : AppColors.primary,
                borderRadius: BorderRadius.circular(2),
              ),
            )),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _continuousMode ? '🎤 Nghe liên tục...' : '🎤 Đang nghe...',
                style: TextStyle(
                  color: _continuousMode ? Colors.white : AppColors.primary,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              if (_liveText.isNotEmpty)
                Text(
                  _liveText,
                  style: TextStyle(
                    color: _continuousMode
                        ? Colors.white70
                        : AppColors.textSecondary,
                    fontSize: 12,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
            ],
          ),
        ),
        GestureDetector(
          onTap: _continuousMode ? _stopContinuous : _stopListening,
          child: Container(
            width: 30, height: 30,
            decoration: BoxDecoration(
              color: _continuousMode ? Colors.white24 : AppColors.primary.withOpacity(0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.stop,
                color: _continuousMode ? Colors.white : AppColors.primary,
                size: 16),
          ),
        ),
      ]),
    );
  }

  Widget _buildInputBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // ==================== MIC BUTTON ====================
          GestureDetector(
            onTap: () {
              if (_continuousMode) {
                _stopContinuous();
              } else if (_isListening) {
                _stopListening();
              } else {
                _toggleContinuous();
              }
            },
            onLongPressStart: (_) {
              if (!_continuousMode) {
                setState(() => _continuousMode = false);
                _startListening();
              }
            },
            onLongPressEnd: (_) {
              if (!_continuousMode) _stopListening();
            },
            child: AnimatedBuilder(
              animation: _micPulse,
              builder: (_, child) => Transform.scale(
                scale: _isListening ? _micPulse.value : 1.0,
                child: child,
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Outer pulse ring
                  if (_isListening || _continuousMode)
                    Container(
                      width: 54, height: 54,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: (_continuousMode
                            ? Colors.green
                            : AppColors.primary).withOpacity(0.15),
                      ),
                    ),
                  // Main button
                  Container(
                    width: 46, height: 46,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: (_isListening || _continuousMode)
                          ? LinearGradient(
                        colors: _continuousMode
                            ? [Colors.green.shade600, Colors.green.shade800]
                            : [AppColors.primary, AppColors.primaryDark],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      )
                          : null,
                      color: (_isListening || _continuousMode)
                          ? null
                          : AppColors.primaryLight,
                    ),
                    child: Icon(
                      _continuousMode
                          ? Icons.mic
                          : (_isListening ? Icons.mic : Icons.mic_none),
                      color: (_isListening || _continuousMode)
                          ? Colors.white
                          : AppColors.primary,
                      size: 22,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(width: 10),

          // Text input
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(24),
              ),
              child: TextField(
                controller: _textCtrl,
                decoration: InputDecoration(
                  hintText: _isListening
                      ? 'Đang nghe...'
                      : 'Nhập câu hỏi hoặc ra lệnh...',
                  hintStyle: TextStyle(
                      color: _isListening
                          ? AppColors.primary
                          : Colors.grey.shade400,
                      fontSize: 13),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 10),
                ),
                onSubmitted: (_) => _sendMessage(),
                maxLines: 4,
                minLines: 1,
                textInputAction: TextInputAction.send,
              ),
            ),
          ),
          const SizedBox(width: 10),

          // Send button
          GestureDetector(
            onTap: _sendMessage,
            child: Container(
              width: 46, height: 46,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  colors: [AppColors.primary, AppColors.primaryDark],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: const Icon(Icons.send, color: Colors.white, size: 20),
            ),
          ),
        ],
      ),
    );
  }
}

// ==================== MESSAGE BUBBLE ====================
class _MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final void Function(String) onSpeak;

  const _MessageBubble({required this.message, required this.onSpeak});

  @override
  Widget build(BuildContext context) {
    final isUser = message.isUser;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isUser)
            Container(
              width: 30, height: 30,
              margin: const EdgeInsets.only(right: 8),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppColors.primary, AppColors.primaryDark],
                  begin: Alignment.topLeft, end: Alignment.bottomRight,
                ),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.smart_toy, color: Colors.white, size: 16),
            ),

          Flexible(
            child: GestureDetector(
              onLongPress: () => onSpeak(message.text),
              child: Container(
                constraints: BoxConstraints(
                    maxWidth: MediaQuery.of(context).size.width * 0.76),
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
                decoration: BoxDecoration(
                  gradient: isUser
                      ? const LinearGradient(
                      colors: [AppColors.primary, AppColors.primaryDark],
                      begin: Alignment.topLeft, end: Alignment.bottomRight)
                      : null,
                  color: message.isAction
                      ? (message.actionType == 'SOS'
                      ? const Color(0xFFFFF3CD)
                      : const Color(0xFFE8F5E9))
                      : (isUser ? null : Colors.white),
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(18),
                    topRight: const Radius.circular(18),
                    bottomLeft: Radius.circular(isUser ? 18 : 4),
                    bottomRight: Radius.circular(isUser ? 4 : 18),
                  ),
                  border: message.isAction
                      ? Border.all(
                      color: message.actionType == 'SOS'
                          ? Colors.orange.shade300
                          : Colors.green.shade300,
                      width: 1)
                      : null,
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withOpacity(0.06), blurRadius: 6)
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Voice badge
                    if (message.isVoice) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        margin: const EdgeInsets.only(bottom: 5),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.mic, color: Colors.white70, size: 10),
                            SizedBox(width: 3),
                            Text('Giọng nói',
                                style: TextStyle(
                                    color: Colors.white70, fontSize: 10)),
                          ],
                        ),
                      ),
                    ],

                    // Action badge
                    if (message.isAction) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        margin: const EdgeInsets.only(bottom: 6),
                        decoration: BoxDecoration(
                          color: message.actionType == 'SOS'
                              ? Colors.red.withOpacity(0.12)
                              : Colors.green.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          message.actionType == 'SOS'
                              ? '🚨 Đang kích hoạt'
                              : '📞 Đang gọi',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: message.actionType == 'SOS'
                                ? Colors.red.shade700
                                : Colors.green.shade700,
                          ),
                        ),
                      ),
                    ],

                    Text(
                      message.text,
                      style: TextStyle(
                        color: isUser
                            ? Colors.white
                            : (message.isAction
                            ? AppColors.textPrimary
                            : AppColors.textPrimary),
                        fontSize: 14,
                        height: 1.5,
                      ),
                    ),

                    const SizedBox(height: 4),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${message.timestamp.hour.toString().padLeft(2, '0')}:${message.timestamp.minute.toString().padLeft(2, '0')}',
                          style: TextStyle(
                            color: isUser
                                ? Colors.white54
                                : AppColors.textSecondary,
                            fontSize: 10,
                          ),
                        ),
                        if (!isUser) ...[
                          const SizedBox(width: 6),
                          GestureDetector(
                            onTap: () => onSpeak(message.text),
                            child: Icon(
                              Icons.volume_up,
                              size: 12,
                              color: Colors.grey.shade400,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),

          if (isUser) const SizedBox(width: 4),
        ],
      ),
    );
  }
}

// ==================== TYPING INDICATOR ====================
class _TypingIndicator extends StatefulWidget {
  const _TypingIndicator();
  @override
  State<_TypingIndicator> createState() => _TypingIndicatorState();
}

class _TypingIndicatorState extends State<_TypingIndicator>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 500))
      ..repeat(reverse: true);
  }

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12, left: 38),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 6)
          ],
        ),
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (_, __) => Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(3, (i) => Container(
              margin: const EdgeInsets.symmetric(horizontal: 2),
              width: 8, height: 8,
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(
                    0.3 + (i == 1 ? _ctrl.value * 0.7 : 0.0)),
                shape: BoxShape.circle,
              ),
            )),
          ),
        ),
      ),
    );
  }
}