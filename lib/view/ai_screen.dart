// lib/view/ai_screen.dart
import 'package:appcaucuu/models/sos_model.dart';
import 'package:appcaucuu/service/ai_service.dart';
import 'package:appcaucuu/theme/constant.dart';
import 'package:appcaucuu/view/sos_active_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:url_launcher/url_launcher.dart';

class AiScreen extends StatefulWidget {
  const AiScreen({super.key});
  @override
  State<AiScreen> createState() => _AiScreenState();
}

class _AiScreenState extends State<AiScreen> with TickerProviderStateMixin {
  final _scrollCtrl = ScrollController();
  final _textCtrl   = TextEditingController();
  final List<ChatMessage> _messages = [];
  final List<Map<String, String>> _history = [];

  bool _loading      = false;
  bool _isListening  = false;
  bool _speechReady  = false;

  final SpeechToText _speech = SpeechToText();
  late AnimationController _micPulseCtrl;
  late Animation<double> _micPulse;

  // ==================== INIT ====================

  @override
  void initState() {
    super.initState();
    _micPulseCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 800));
    _micPulse = Tween<double>(begin: 1.0, end: 1.3).animate(
        CurvedAnimation(parent: _micPulseCtrl, curve: Curves.easeInOut));

    _initSpeech();
    _addWelcome();
  }

  Future<void> _initSpeech() async {
    _speechReady = await _speech.initialize(
      onStatus: (s) {
        if (s == 'done' || s == 'notListening') {
          setState(() => _isListening = false);
          _micPulseCtrl.stop();
        }
      },
      onError: (e) {
        setState(() => _isListening = false);
        _micPulseCtrl.stop();
      },
    );
    setState(() {});
  }

  void _addWelcome() {
    _messages.add(ChatMessage(
      text: '👋 Xin chào! Tôi là AI trợ lý khẩn cấp của AppCauCuu.\n\n'
          'Tôi có thể giúp bạn:\n'
          '🚨 Kích hoạt cầu cứu khẩn cấp\n'
          '🚔 Gọi công an (113), cứu hỏa (114), cấp cứu (115)\n'
          '💊 Hướng dẫn sơ cứu chi tiết\n'
          '🔥 Xử lý hỏa hoạn, tai nạn, thiên tai\n'
          '😷 Tư vấn sức khỏe khẩn cấp\n'
          '🏠 An toàn gia đình\n\n'
          'Bạn cần hỗ trợ gì không? Hãy gõ hoặc nhấn giữ 🎤 để nói!',
      isUser: false,
      timestamp: DateTime.now(),
    ));
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    _textCtrl.dispose();
    _speech.stop();
    _micPulseCtrl.dispose();
    super.dispose();
  }

  // ==================== SEND MESSAGE ====================

  Future<void> _sendMessage([String? voiceText]) async {
    final text = (voiceText ?? _textCtrl.text).trim();
    if (text.isEmpty || _loading) return;
    _textCtrl.clear();

    setState(() {
      _messages.add(ChatMessage(text: text, isUser: true, timestamp: DateTime.now()));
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
        _messages.add(ChatMessage(text: response.text, isUser: false, timestamp: DateTime.now()));
        _loading = false;
      });
    }
    _scrollToBottom();
  }

  void _handleAction(String action, String responseText) {
    // Show AI response text first
    final displayText = responseText.isNotEmpty ? responseText : _actionText(action);
    setState(() {
      _messages.add(ChatMessage(text: displayText, isUser: false, timestamp: DateTime.now()));
      _loading = false;
    });
    _scrollToBottom();

    switch (action) {
      case 'SOS':
        HapticFeedback.heavyImpact();
        Future.delayed(const Duration(seconds: 1), () {
          if (mounted) Navigator.push(context, MaterialPageRoute(builder: (_) => const SosActiveScreen()));
        });
        break;
      case 'CALL_POLICE':
        Future.delayed(const Duration(milliseconds: 800), () => launchUrl(Uri.parse('tel:113')));
        break;
      case 'CALL_FIRE':
        Future.delayed(const Duration(milliseconds: 800), () => launchUrl(Uri.parse('tel:114')));
        break;
      case 'CALL_AMBULANCE':
        Future.delayed(const Duration(milliseconds: 800), () => launchUrl(Uri.parse('tel:115')));
        break;
    }
  }

  String _actionText(String action) {
    switch (action) {
      case 'SOS':           return '🚨 Đang kích hoạt cầu cứu khẩn cấp...';
      case 'CALL_POLICE':   return '🚔 Đang gọi Công an 113...';
      case 'CALL_FIRE':     return '🚒 Đang gọi Cứu hỏa 114...';
      case 'CALL_AMBULANCE': return '🚑 Đang gọi Cấp cứu 115...';
      default: return '';
    }
  }

  // ==================== VOICE ====================

  Future<void> _startListening() async {
    if (!_speechReady) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Thiết bị không hỗ trợ giọng nói')));
      return;
    }

    final micPermission = await _speech.hasPermission;
    if (!micPermission) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Chưa cấp quyền micro. Vào Cài đặt → Quyền ứng dụng.')));
      return;
    }

    setState(() => _isListening = true);
    _micPulseCtrl.repeat(reverse: true);
    HapticFeedback.lightImpact();

    await _speech.listen(
      onResult: (result) {
        if (result.finalResult && result.recognizedWords.isNotEmpty) {
          setState(() => _isListening = false);
          _micPulseCtrl.stop();
          _sendMessage(result.recognizedWords);
        }
      },
      localeId: 'vi_VN',
      listenMode: ListenMode.confirmation,
      pauseFor: const Duration(seconds: 3),
    );
  }

  Future<void> _stopListening() async {
    if (!_isListening) return;
    await _speech.stop();
    setState(() => _isListening = false);
    _micPulseCtrl.stop();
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

  // ==================== BUILD ====================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.smart_toy, size: 22),
            SizedBox(width: 8),
            Text('AI Trợ Lý'),
          ],
        ),
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_outlined),
            tooltip: 'Cuộc trò chuyện mới',
            onPressed: () {
              setState(() { _messages.clear(); _history.clear(); _addWelcome(); });
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Quick actions
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _QuickBtn('🔥 Khi cháy', () => _sendMessage('Khi xảy ra hỏa hoạn tôi phải làm gì?')),
                  _QuickBtn('🚗 Tai nạn', () => _sendMessage('Xử lý tai nạn giao thông như thế nào?')),
                  _QuickBtn('💊 Sơ cứu', () => _sendMessage('Hướng dẫn sơ cứu cơ bản đầy đủ')),
                  _QuickBtn('🌊 Lũ lụt', () => _sendMessage('Khi bị lũ lụt tôi cần làm gì?')),
                  _QuickBtn('⚡ Điện giật', () => _sendMessage('Xử lý khi người bị điện giật')),
                  _QuickBtn('🚨 Cầu cứu', () => _sendMessage('Tôi cần cầu cứu khẩn cấp ngay bây giờ')),
                ],
              ),
            ),
          ),

          // Messages
          Expanded(
            child: ListView.builder(
              controller: _scrollCtrl,
              padding: const EdgeInsets.all(16),
              itemCount: _messages.length + (_loading ? 1 : 0),
              itemBuilder: (_, i) {
                if (i == _messages.length) return const _TypingIndicator();
                return _Bubble(message: _messages[i]);
              },
            ),
          ),

          // Listening banner
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            child: _isListening
                ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              color: AppColors.primaryLight,
              child: Row(
                children: [
                  AnimatedBuilder(
                    animation: _micPulse,
                    builder: (_, __) => Transform.scale(
                      scale: _micPulse.value,
                      child: Container(
                        width: 10, height: 10,
                        decoration: const BoxDecoration(
                            color: AppColors.primary, shape: BoxShape.circle),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text('🎤 Đang nghe... Nói xong sẽ tự gửi',
                        style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w500)),
                  ),
                  GestureDetector(
                    onTap: _stopListening,
                    child: const Icon(Icons.stop_circle, color: AppColors.primary, size: 22),
                  ),
                ],
              ),
            )
                : const SizedBox.shrink(),
          ),

          // Input bar
          Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 8, offset: const Offset(0, -2))],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                // Mic button
                GestureDetector(
                  onLongPressStart: (_) => _startListening(),
                  onLongPressEnd: (_) => _stopListening(),
                  onTap: () {
                    if (_isListening) _stopListening();
                    else _startListening();
                  },
                  child: AnimatedBuilder(
                    animation: _micPulse,
                    builder: (_, __) => Transform.scale(
                      scale: _isListening ? _micPulse.value : 1.0,
                      child: Container(
                        width: 46, height: 46,
                        decoration: BoxDecoration(
                          gradient: _isListening
                              ? const LinearGradient(colors: [AppColors.primary, AppColors.primaryDark])
                              : null,
                          color: _isListening ? null : AppColors.primaryLight,
                          shape: BoxShape.circle,
                          boxShadow: _isListening ? [BoxShadow(
                            color: AppColors.primary.withOpacity(0.4),
                            blurRadius: 8, spreadRadius: 2,
                          )] : null,
                        ),
                        child: Icon(
                          _isListening ? Icons.mic : Icons.mic_none,
                          color: _isListening ? Colors.white : AppColors.primary,
                        ),
                      ),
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
                      decoration: const InputDecoration(
                        hintText: 'Nhập câu hỏi hoặc lệnh...',
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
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
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [AppColors.primary, AppColors.primaryDark],
                        begin: Alignment.topLeft, end: Alignment.bottomRight,
                      ),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.send, color: Colors.white, size: 20),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ==================== WIDGETS ====================

class _QuickBtn extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _QuickBtn(this.label, this.onTap);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.primaryLight,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.primary.withOpacity(0.3)),
        ),
        child: Text(label,
            style: const TextStyle(color: AppColors.primary, fontSize: 12, fontWeight: FontWeight.w500)),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final ChatMessage message;
  const _Bubble({required this.message});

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
              width: 32, height: 32,
              margin: const EdgeInsets.only(right: 8),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppColors.primary, AppColors.primaryDark],
                  begin: Alignment.topLeft, end: Alignment.bottomRight,
                ),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.smart_toy, color: Colors.white, size: 18),
            ),
          Flexible(
            child: Container(
              constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                gradient: isUser
                    ? const LinearGradient(colors: [AppColors.primary, AppColors.primaryDark],
                    begin: Alignment.topLeft, end: Alignment.bottomRight)
                    : null,
                color: isUser ? null : Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: Radius.circular(isUser ? 18 : 4),
                  bottomRight: Radius.circular(isUser ? 4 : 18),
                ),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 6)],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(message.text,
                    style: TextStyle(
                      color: isUser ? Colors.white : AppColors.textPrimary,
                      fontSize: 14, height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${message.timestamp.hour.toString().padLeft(2, '0')}:${message.timestamp.minute.toString().padLeft(2, '0')}',
                    style: TextStyle(
                      color: isUser ? Colors.white54 : AppColors.textSecondary,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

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
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 600))
      ..repeat(reverse: true);
  }

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12, left: 40),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(18),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 6)],
        ),
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (_, __) => Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(3, (i) => Container(
              margin: const EdgeInsets.symmetric(horizontal: 2),
              width: 8, height: 8,
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.3 + (i == 1 ? _ctrl.value * 0.7 : 0)),
                shape: BoxShape.circle,
              ),
            )),
          ),
        ),
      ),
    );
  }
}